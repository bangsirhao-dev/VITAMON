import concurrent.futures
import json
import os
import tempfile
import unittest
from datetime import datetime
from app import Inventory, RuleError, week_key

class InventoryTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.store = Inventory(os.path.join(self.temp.name,'test.sqlite3'))
        self.now = datetime.fromisoformat('2026-11-29T04:00:00+00:00').timestamp()
        self.you = self.store.session('you',self.now)['token']
        self.friend = self.store.session('friend',self.now)['token']
    def tearDown(self):
        self.temp.cleanup()
    def call(self,route,body=None,key=None,token=None,at=None):
        return self.store.request(token or self.you,route,body,key or os.urandom(8).hex(),self.now if at is None else at)
    def snapshot(self,token=None):
        return self.call('snapshot',token=token)['snapshot']
    def pair(self):
        snap = self.snapshot()
        return next(i for i in snap['items'] if i['rarity']=='R'),next(i for i in snap['peers'] if i['rarity']=='R')
    def offer(self):
        a,b = self.pair()
        return self.call('offer',{'offered':a['id'],'wanted':b['id']})['result']['offer_id'],a,b
    def test_vitamon_species_and_health_boundary(self):
        for species in ['thunder','blaze','ori','sprout','aqua']:
            with self.subTest(species=species):
                inventory = Inventory(os.path.join(self.temp.name,species+'.sqlite3'))
                token = inventory.session('you',self.now)['token']
                with self.assertRaises(RuleError):
                    inventory.request(token,'hatch',{'species':species,'steps':4000},'bad',self.now)
                result = inventory.request(token,'hatch',{'species':species},'new',self.now)
                pet = next(p for p in result['snapshot']['items'] if p['id']==result['result']['item_id'])
                self.assertEqual(pet['species'],species)
    def test_auth_and_payload_boundary(self):
        with self.assertRaises(RuleError): self.call('snapshot',token='bad')
        with self.assertRaises(RuleError): self.call('interact',{'kind':'view','sleepHours':8})
        self.assertNotIn('health',json.dumps(self.snapshot()).lower())
    def test_weekly_art_claim_and_pity(self):
        with self.store.db() as db:
            for n in range(9):
                db.execute('INSERT INTO eggs VALUES(?,?,?,?)',('you',f'old-{n}','N',self.now-100+n))
        result = self.call('hatch',{'species':'nimo'},key='weekly')
        item = next(i for i in result['snapshot']['items'] if i['id']==result['result']['item_id'])
        self.assertIn(item['rarity'],['SR','SSR','隐藏'])
        self.assertEqual(result,self.call('hatch',{'species':'nimo'},key='weekly'))
        with self.assertRaises(RuleError): self.call('hatch',{'species':'mori'})
        self.assertEqual(len(result['snapshot']['items']),6)
    def test_interactions_one_per_day_and_no_client_time(self):
        before = self.snapshot()['interaction_days']
        self.call('interact',{'kind':'view'}); self.call('interact',{'kind':'favorite'})
        self.assertEqual(self.snapshot()['interaction_days'],before+1)
        with self.assertRaises(RuleError): self.call('interact',{'kind':'view','date':'2030-01-01'})
    def test_atomic_fusion_and_replay(self):
        ids = [i['id'] for i in self.snapshot()['items'] if i['rarity']=='N'][:3]
        result = self.call('fuse',{'material_ids':ids},key='fusion')
        self.assertEqual(result['snapshot']['dust'],65)
        self.assertEqual(sum(i['rarity']=='N' for i in result['snapshot']['items']),1)
        self.assertEqual(result,self.call('fuse',{'material_ids':ids},key='fusion'))
        with self.assertRaises(RuleError): self.call('fuse',{'material_ids':ids})
        self.assertEqual(len(self.snapshot()['items']),3)
    def test_locked_fusion_and_invalid_materials_rollback(self):
        ids = [i['id'] for i in self.snapshot()['items'] if i['rarity']=='N'][:3]
        self.call('lock',{'item_id':ids[0],'locked':True})
        before = self.snapshot()
        with self.assertRaises(RuleError): self.call('fuse',{'material_ids':ids})
        self.assertEqual(before['items'],self.snapshot()['items']); self.assertEqual(self.snapshot()['dust'],75)
        with self.assertRaises(RuleError): self.call('fuse',{'material_ids':[ids[1]]*3})
    def test_exchange_lock_cancel_and_expiration(self):
        offer,a,b = self.offer()
        self.assertEqual(next(i for i in self.snapshot()['items'] if i['id']==a['id'])['locked'],offer)
        with self.assertRaises(RuleError): self.call('offer',{'offered':a['id'],'wanted':b['id']})
        self.call('cancel',{'offer_id':offer})
        self.assertTrue(all(i['locked'] is None for i in self.snapshot()['items']))
        offer,a,b = self.offer()
        fresh = self.store.session('you',self.now+86401)['token']
        snap = self.call('snapshot',token=fresh,at=self.now+86401)['snapshot']
        self.assertEqual(next(o for o in snap['offers'] if o['id']==offer)['status'],'expired')
        self.assertTrue(all(i['locked'] is None for i in snap['items']))
    def test_exchange_receiver_only_and_bilateral_commit(self):
        offer,a,b = self.offer()
        with self.assertRaises(RuleError): self.call('accept',{'offer_id':offer})
        self.call('accept',{'offer_id':offer},token=self.friend,key='accept')
        self.assertIn(b['id'],[i['id'] for i in self.snapshot()['items']])
        self.assertIn(a['id'],[i['id'] for i in self.snapshot(self.friend)['items']])
        self.call('accept',{'offer_id':offer},token=self.friend,key='accept')
        self.assertEqual(len(self.snapshot()['items']),5)
        with self.assertRaises(RuleError): self.call('offer',{'offered':b['id'],'wanted':a['id']})
    def test_concurrent_accept_exactly_once(self):
        offer,a,b = self.offer()
        def accept(n):
            try: self.call('accept',{'offer_id':offer},token=self.friend,key=f'accept-{n}'); return True
            except RuleError: return False
        with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
            results = list(pool.map(accept,[1,2]))
        self.assertEqual(sum(results),1)
        with self.store.db() as db:
            self.assertEqual(db.execute("SELECT COUNT(*) FROM ledger WHERE kind='exchange'").fetchone()[0],2)
    def test_account_holding_quota_and_idempotency_mismatch(self):
        a,b = self.pair()
        with self.store.db() as db: db.execute('UPDATE accounts SET created=? WHERE id=?',(self.now,'you'))
        with self.assertRaises(RuleError): self.call('offer',{'offered':a['id'],'wanted':b['id']})
        with self.store.db() as db:
            db.execute('UPDATE accounts SET created=? WHERE id=?',(self.now-20*86400,'you'))
            for n in range(2): db.execute('INSERT INTO ledger VALUES(?,?,?,?,?,?)',(f'quota-{n}','exchange',a['id'],'you','friend',self.now))
        with self.assertRaises(RuleError): self.call('offer',{'offered':a['id'],'wanted':b['id']})
        self.call('interact',{'kind':'view'},key='same')
        with self.assertRaises(RuleError): self.call('interact',{'kind':'story'},key='same')

if __name__=='__main__': unittest.main(verbosity=2)
