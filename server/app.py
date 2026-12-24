"""OffDuty art inventory sandbox. Loopback only; no HealthKit/private-companion API.
Production sign-in, deployment and account recovery are intentionally not implied.
"""
import argparse
import hashlib
import json
import secrets
import sqlite3
import time
import uuid
from contextlib import contextmanager
from datetime import datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from zoneinfo import ZoneInfo

RARITIES = ['N', 'R', 'SR', 'SSR', '隐藏']
SPECIES = ['thunder', 'blaze', 'ori', 'sprout', 'aqua', 'nimo', 'velo', 'mori', 'nimbus']
ODDS = [70, 24, 5, .9, .1]
COST = {'N': 10, 'R': 25, 'SR': 60}

class RuleError(Exception):
    def __init__(self, message, status=409):
        self.message, self.status = message, status

def week_key(now, zone='Asia/Shanghai'):
    local = datetime.fromtimestamp(now, ZoneInfo(zone))
    return (local - timedelta(days=local.weekday())).date().isoformat()

class Inventory:
    def __init__(self, path):
        self.path = path
        with self.db() as db:
            db.executescript('''
            PRAGMA journal_mode=WAL;
            CREATE TABLE IF NOT EXISTS accounts(id TEXT PRIMARY KEY, created REAL, zone TEXT, dust INTEGER DEFAULT 0);
            CREATE TABLE IF NOT EXISTS sessions(digest TEXT PRIMARY KEY, account TEXT, expires REAL);
            CREATE TABLE IF NOT EXISTS items(id TEXT PRIMARY KEY, owner TEXT, species TEXT, rarity TEXT, acquired REAL, locked TEXT, origin TEXT);
            CREATE TABLE IF NOT EXISTS offers(id TEXT PRIMARY KEY, sender TEXT, receiver TEXT, offered TEXT, wanted TEXT, created REAL, expires REAL, status TEXT);
            CREATE TABLE IF NOT EXISTS interactions(account TEXT, day TEXT, week TEXT, PRIMARY KEY(account,day));
            CREATE TABLE IF NOT EXISTS eggs(account TEXT, week TEXT, rarity TEXT, created REAL, PRIMARY KEY(account,week));
            CREATE TABLE IF NOT EXISTS ledger(id TEXT PRIMARY KEY, kind TEXT, item TEXT, actor TEXT, peer TEXT, created REAL);
            CREATE TABLE IF NOT EXISTS requests(account TEXT, key TEXT, signature TEXT, response TEXT, PRIMARY KEY(account,key));
            ''')

    @contextmanager
    def db(self):
        db = sqlite3.connect(self.path, timeout=10)
        db.row_factory = sqlite3.Row
        db.execute('BEGIN IMMEDIATE')
        try:
            yield db
            db.commit()
        except Exception:
            db.rollback()
            raise
        finally:
            db.close()

    def session(self, alias, now=None):
        if alias not in ('you', 'friend'):
            raise RuleError('Only the two sandbox accounts are available.', 400)
        now = time.time() if now is None else now
        token = secrets.token_urlsafe(32)
        with self.db() as db:
            if not db.execute('SELECT 1 FROM accounts WHERE id=?', (alias,)).fetchone():
                db.execute('INSERT INTO accounts VALUES(?,?,?,?)', (alias, now-21*86400, 'Asia/Shanghai', 75))
                for index in range(5):
                    species = 'nimo' if alias == 'you' or index < 4 else 'mori'
                    rarity = 'N' if index < 4 else 'R'
                    self._issue(db, alias, species, rarity, now-8*86400, 'sandbox_seed')
                # Explicit fixtures, not user interaction evidence.
                start = datetime.fromisoformat(week_key(now)).replace(tzinfo=ZoneInfo('Asia/Shanghai'))
                for offset in range(min(3, datetime.fromtimestamp(now, ZoneInfo('Asia/Shanghai')).weekday()+1)):
                    day = (start + timedelta(days=offset)).date().isoformat()
                    db.execute('INSERT INTO interactions VALUES(?,?,?)', (alias, day, week_key(now)))
            db.execute('DELETE FROM sessions WHERE expires<=?', (now,))
            db.execute('INSERT INTO sessions VALUES(?,?,?)', (hashlib.sha256(token.encode()).hexdigest(), alias, now+86400))
        return {'token': token, 'account': alias, 'sandbox': True}

    def authenticate(self, token, now):
        with self.db() as db:
            row = db.execute('SELECT account FROM sessions WHERE digest=? AND expires>?', (hashlib.sha256(token.encode()).hexdigest(), now)).fetchone()
            if not row:
                raise RuleError('Session expired. Reconnect the sandbox.', 401)
            return row['account']

    def _issue(self, db, owner, species, rarity, now, origin):
        item = str(uuid.uuid4())
        db.execute('INSERT INTO items VALUES(?,?,?,?,?,NULL,?)', (item, owner, species, rarity, now, origin))
        db.execute('INSERT INTO ledger VALUES(?,?,?,?,?,?)', (str(uuid.uuid4()), origin, item, owner, None, now))
        return item

    def _expire(self, db, now):
        for row in db.execute("SELECT * FROM offers WHERE status='pending' AND expires<=?", (now,)).fetchall():
            db.execute("UPDATE offers SET status='expired' WHERE id=?", (row['id'],))
            db.execute('UPDATE items SET locked=NULL WHERE locked=?', (row['id'],))

    def _account(self, db, account):
        row = db.execute('SELECT * FROM accounts WHERE id=?', (account,)).fetchone()
        if not row:
            raise RuleError('Unknown account.', 404)
        return row

    def _eligible(self, db, account, item, now):
        profile = self._account(db, account)
        if now-profile['created'] < 14*86400 or now-item['acquired'] < 7*86400:
            raise RuleError('Account needs 14 days; artwork needs 7 days of ownership.')
        completed = db.execute("SELECT created FROM ledger WHERE kind='exchange' AND actor=?", (account,)).fetchall()
        if sum(week_key(row['created'], profile['zone']) == week_key(now, profile['zone']) for row in completed) >= 2:
            raise RuleError('Weekly limit: two completed exchanges per account.')

    def _snapshot(self, db, account, now):
        profile = self._account(db, account)
        items = [dict(row) for row in db.execute('SELECT * FROM items WHERE owner=? ORDER BY acquired,id', (account,))]
        offers = [dict(row) for row in db.execute('SELECT * FROM offers WHERE sender=? OR receiver=? ORDER BY created DESC LIMIT 30', (account, account))]
        tasks = db.execute('SELECT COUNT(*) FROM interactions WHERE account=? AND week=?', (account, week_key(now, profile['zone']))).fetchone()[0]
        claimed = bool(db.execute('SELECT 1 FROM eggs WHERE account=? AND week=?', (account, week_key(now, profile['zone']))).fetchone())
        misses = 0
        for row in db.execute('SELECT rarity FROM eggs WHERE account=? ORDER BY created DESC', (account,)):
            if row['rarity'] in ('SR', 'SSR', '隐藏'):
                break
            misses += 1
        # Only artwork fields leave this service. No private inventory, health scores or training records exist here.
        peers = [dict(row) for row in db.execute('SELECT id,owner,species,rarity,acquired,locked,origin FROM items WHERE owner<>? AND locked IS NULL', (account,))]
        return {'account': account, 'sandbox': True, 'dust': profile['dust'], 'items': items, 'offers': offers, 'peers': peers,
                'interaction_days': tasks, 'egg_claimed': claimed, 'misses': misses, 'server_time': now}

    def request(self, token, route, body=None, key=None, now=None):
        now = time.time() if now is None else now
        account = self.authenticate(token, now)
        body = body or {}
        allowed = {'snapshot': set(), 'interact': {'kind'}, 'hatch': {'species'}, 'fuse': {'material_ids'},
                   'offer': {'offered', 'wanted'}, 'accept': {'offer_id'}, 'cancel': {'offer_id'}, 'lock': {'item_id','locked'}}
        if route not in allowed or set(body) != allowed[route]:
            raise RuleError('Unexpected fields or route. Health and private-companion payloads are not accepted.', 400)
        if route != 'snapshot' and (not key or len(key)>128):
            raise RuleError('An idempotency key is required.', 400)
        signature = json.dumps([route, body], sort_keys=True)
        with self.db() as db:
            self._expire(db, now)
            if route != 'snapshot':
                old = db.execute('SELECT * FROM requests WHERE account=? AND key=?', (account, key)).fetchone()
                if old:
                    if old['signature'] != signature:
                        raise RuleError('Idempotency key was used with different input.')
                    return json.loads(old['response'])
            result = {}
            if route == 'interact':
                if body['kind'] not in ('view', 'favorite', 'story'):
                    raise RuleError('Unsupported collection interaction.', 400)
                zone = self._account(db, account)['zone']
                day = datetime.fromtimestamp(now, ZoneInfo(zone)).date().isoformat()
                db.execute('INSERT OR IGNORE INTO interactions VALUES(?,?,?)', (account, day, week_key(now, zone)))
            elif route == 'hatch':
                species = body['species']
                if species not in SPECIES:
                    raise RuleError('Unknown species.', 400)
                snapshot = self._snapshot(db, account, now)
                if snapshot['interaction_days'] < 3 or snapshot['egg_claimed']:
                    raise RuleError('Three collection interaction days are needed; one art egg per week.')
                weights = [0 if snapshot['misses'] >= 9 and i<2 else w for i,w in enumerate(ODDS)]
                roll = secrets.SystemRandom().random()*sum(weights)
                rarity = RARITIES[-1]
                for candidate, weight in zip(RARITIES, weights):
                    if roll < weight:
                        rarity = candidate
                        break
                    roll -= weight
                duplicate = db.execute('SELECT 1 FROM items WHERE owner=? AND species=? AND rarity=?', (account,species,rarity)).fetchone()
                item = self._issue(db, account, species, rarity, now, 'art_egg')
                if duplicate:
                    db.execute('UPDATE accounts SET dust=dust+25 WHERE id=?', (account,))
                db.execute('INSERT INTO eggs VALUES(?,?,?,?)', (account, week_key(now, self._account(db, account)['zone']), rarity, now))
                result['item_id'] = item
            elif route == 'fuse':
                ids = body['material_ids']
                if not isinstance(ids,list) or len(ids)!=3 or len(set(ids))!=3:
                    raise RuleError('Select three distinct duplicate artworks.', 400)
                rows = [db.execute('SELECT * FROM items WHERE id=? AND owner=?', (item, account)).fetchone() for item in ids]
                if any(row is None or row['locked'] for row in rows):
                    raise RuleError('Material is missing or locked.')
                first = rows[0]
                if first['rarity'] not in COST or any((row['species'],row['rarity']) != (first['species'],first['rarity']) for row in rows):
                    raise RuleError('Materials must share species and rarity N, R or SR.')
                count = db.execute('SELECT COUNT(*) FROM items WHERE owner=? AND species=? AND rarity=?', (account,first['species'],first['rarity'])).fetchone()[0]
                if count <= 3 or self._account(db, account)['dust'] < COST[first['rarity']]:
                    raise RuleError('Keep one copy and provide enough art stardust.')
                for item in ids:
                    db.execute('DELETE FROM items WHERE id=?', (item,))
                    db.execute('INSERT INTO ledger VALUES(?,?,?,?,?,?)', (str(uuid.uuid4()),'fusion_consumed',item,account,None,now))
                db.execute('UPDATE accounts SET dust=dust-? WHERE id=?', (COST[first['rarity']], account))
                result['item_id'] = self._issue(db, account, first['species'], RARITIES[RARITIES.index(first['rarity'])+1], now, 'art_fusion')
            elif route == 'lock':
                if not isinstance(body['locked'],bool):
                    raise RuleError('Lock value must be boolean.',400)
                item = db.execute('SELECT * FROM items WHERE id=? AND owner=?',(body['item_id'],account)).fetchone()
                if not item or item['locked'] not in (None,'favorite'):
                    raise RuleError('Item is missing or reserved for exchange.')
                db.execute('UPDATE items SET locked=? WHERE id=?',('favorite' if body['locked'] else None,item['id']))
            elif route == 'offer':
                offered = db.execute('SELECT * FROM items WHERE id=? AND owner=?', (body['offered'], account)).fetchone()
                wanted = db.execute('SELECT * FROM items WHERE id=?', (body['wanted'],)).fetchone()
                if not offered or not wanted or wanted['owner']==account or offered['locked'] or wanted['locked'] or offered['rarity']!=wanted['rarity']:
                    raise RuleError('Choose available artworks of the same rarity from different owners.')
                self._eligible(db,account,offered,now); self._eligible(db,wanted['owner'],wanted,now)
                pending = db.execute("SELECT COUNT(*) FROM offers WHERE sender=? AND status='pending'", (account,)).fetchone()[0]
                if pending >= 2:
                    raise RuleError('At most two outgoing proposals may be pending.')
                offer_id = str(uuid.uuid4())
                db.execute('INSERT INTO offers VALUES(?,?,?,?,?,?,?,?)', (offer_id,account,wanted['owner'],offered['id'],wanted['id'],now,now+86400,'pending'))
                db.execute('UPDATE items SET locked=? WHERE id=?', (offer_id,offered['id']))
                result['offer_id'] = offer_id
            elif route in ('accept','cancel'):
                offer = db.execute('SELECT * FROM offers WHERE id=?', (body['offer_id'],)).fetchone()
                if not offer or offer['status']!='pending':
                    raise RuleError('Proposal is no longer pending.')
                if route == 'cancel':
                    if account not in (offer['sender'],offer['receiver']):
                        raise RuleError('This proposal is not yours.', 403)
                    db.execute("UPDATE offers SET status='cancelled' WHERE id=?", (offer['id'],))
                    db.execute('UPDATE items SET locked=NULL WHERE locked=?', (offer['id'],))
                else:
                    if account != offer['receiver']:
                        raise RuleError('Only the receiving account can accept.', 403)
                    a = db.execute('SELECT * FROM items WHERE id=?', (offer['offered'],)).fetchone()
                    b = db.execute('SELECT * FROM items WHERE id=?', (offer['wanted'],)).fetchone()
                    if not a or not b or a['owner']!=offer['sender'] or b['owner']!=account or a['locked']!=offer['id'] or b['locked'] or a['rarity']!=b['rarity']:
                        raise RuleError('Artwork ownership or lock changed; no transfer was made.')
                    self._eligible(db,a['owner'],a,now); self._eligible(db,b['owner'],b,now)
                    db.execute('UPDATE items SET owner=?, acquired=?, locked=NULL WHERE id=?', (account,now,a['id']))
                    db.execute('UPDATE items SET owner=?, acquired=?, locked=NULL WHERE id=?', (offer['sender'],now,b['id']))
                    db.execute("UPDATE offers SET status='completed' WHERE id=?", (offer['id'],))
                    for item,owner,peer in [(a['id'],account,offer['sender']),(b['id'],offer['sender'],account)]:
                        db.execute('INSERT INTO ledger VALUES(?,?,?,?,?,?)', (str(uuid.uuid4()),'exchange',item,owner,peer,now))
            response = {'result': result, 'snapshot': self._snapshot(db, account, now)}
            if route != 'snapshot':
                db.execute('INSERT INTO requests VALUES(?,?,?,?)', (account,key,signature,json.dumps(response)))
            return response

def serve(path, port):
    inventory = Inventory(path)
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            pass # No session tokens or identifiers in logs.
        def do_GET(self):
            self.handle_request(False)
        def do_POST(self):
            self.handle_request(True)
        def handle_request(self, post):
            try:
                length = int(self.headers.get('Content-Length','0'))
                if length>16384:
                    raise RuleError('Payload too large.',413)
                body = json.loads(self.rfile.read(length) or b'{}') if post else {}
                if not isinstance(body,dict):
                    raise RuleError('JSON object required.',400)
                if self.path=='/sandbox/session' and post and set(body)=={'alias'}:
                    result = inventory.session(body['alias'])
                elif self.path.startswith('/v1/'):
                    route = self.path[4:]
                    if (route=='snapshot') == post:
                        raise RuleError('Method not allowed.',405)
                    auth = self.headers.get('Authorization','')
                    if not auth.startswith('Bearer '):
                        raise RuleError('Authentication required.',401)
                    result = inventory.request(auth[7:],route,body,self.headers.get('Idempotency-Key'))
                else:
                    raise RuleError('Not found.',404)
                self.reply(200,result)
            except RuleError as error:
                self.reply(error.status,{'error':error.message})
            except (ValueError,TypeError,sqlite3.IntegrityError):
                self.reply(400,{'error':'Invalid request; nothing was changed.'})
            except Exception:
                self.reply(500,{'error':'Server error; transaction rolled back.'})
        def reply(self, status, result):
            data = json.dumps(result,ensure_ascii=False).encode()
            self.send_response(status)
            self.send_header('Content-Type','application/json; charset=utf-8')
            self.send_header('Content-Length',str(len(data)))
            self.send_header('Cache-Control','no-store')
            self.end_headers(); self.wfile.write(data)
    print(f'VITAMON artwork sandbox listening at http://127.0.0.1:{port}',flush=True)
    ThreadingHTTPServer(('127.0.0.1',port),Handler).serve_forever()

if __name__=='__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--sandbox',action='store_true',required=True,help='Development accounts and seeded inventory only.')
    parser.add_argument('--db',default='server/sandbox.sqlite3')
    parser.add_argument('--port',type=int,default=8765)
    options = parser.parse_args()
    serve(options.db,options.port)
