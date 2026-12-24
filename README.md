# VITAMON｜维他萌

依据《Product Manager》V1 玩法、ChatGPT《OffDuty》最新品牌方案及用户五系角色稿开发的 iPhone / Apple Watch SwiftUI 项目。品牌现为 VITAMON，口号 HEALTH · HATCH · GROW；最低系统 iOS 17、watchOS 10。

![双端原生页面预览](docs/previews/offduty-overview.png)

## 本机运行

```bash
bash scripts/preview.sh
```

打开 `Preview/output/OffDuty Preview.app`，体验今日、伙伴、孵化、融合、图鉴五页。每个手机面板都是同一套可交互 SwiftUI 页面，底部导航可切换；顶栏设置按钮打开健康、目标、隐私与模式设置。

艺术发行／交换演示需要本机服务。在另一个终端运行：

```bash
python3 server/app.py --sandbox
```

在 **图鉴 → 艺术收藏 → 连接本机艺术交换演示** 连接两个演示账号。可领取独立艺术蛋、融合副本、锁定收藏、发送提议、撤销以及模拟对方确认。服务器只监听 `127.0.0.1:8765`，会话只存在客户端内存，数据库位于被 Git 忽略的 `server/sandbox.sqlite3`。它使用真实 SQLite 事务处理演示库存，不能据此宣称已经开放真实用户交易。

本机现已安装 Xcode 27.2，双端原生模拟器目标已构建通过，并已在 iPhone 18 Pro 与 Apple Watch Series 12 46mm 模拟器运行。Mac 预览仍使用共享演示存档，不读取个人健康数据、不保存真实体能训练，也不代表配对 WatchConnectivity 验收通过。

## V1 规则与实现

| 机制 | 当前行为 |
| --- | --- |
| 入门伙伴 | 选择月／星／森／云属性，固定获得 N；不占周蛋与保底 |
| 私人周蛋 | E1 至 E4：本周 1／3／5／6 有效日；E4 还需近 28 日 18 天 |
| 有效日 | 授权活动达到个人目标，或完成自己选择的完整活动／恢复计划；一天最多一次，未授权有同等机会 |
| 结算 | 固定账户日历时区、周一开始；周末结束后预留 48 小时；一周只领取最高档一枚 |
| 孵化 | 四档公开概率；连续 9 次未获得 SR+，第 10 次按池内相对权重至少 SR |
| 稀有度 | N／R／SR／SSR／隐藏；五系角色 × 五档 = 25 款 VITAMON 核心设计；旧系列保留 |
| 个体成长 | 每只私人伙伴独立 XP；行动开始时确定归属；核心伙伴 Lv.1 幼体、Lv.5 成长体、Lv.20 觉醒体，Lv.10 星光与装饰另保留；可选择探索／休养／平衡主题 |
| 成长上限 | 至少五分钟可记录成长；保留原规则：每个 UTC 日前三次行动各 30 XP，每 120 XP 升一级 |
| 游戏健康度 | 近七日活力 40%、休养 40%、陪伴 20%；缺失项不补零，至少两项可用才显示总分 |
| 状态 | 70+ 焕活、40–69 平稳、低于 40 休养；不造成死亡、丢失或降稀有度，不影响艺术发行与交换 |
| 私人融合 | 同属性 N／R／SR 副本 × 3 ＋ 10／25／60 私人星尘，确定获得下一档；保留唯一款、随身与锁定项 |
| 艺术蛋 | 独立收藏互动累计三天，每周一枚；概率 70／24／5／0.9／0.1%，独立保底 |
| 艺术融合 | 服务端独立库存与星尘，配方同上；不接受私人伙伴材料 |
| 艺术交换 | 同阶一对一、账号满 14 天、持有满 7 天、每周最多两次、提议 24 小时、免费；服务端双方原子过户 |
| 来源与存档 | 私人事件账本、艺术实例与来源事件；编号不表示限量，Not minted，不是 NFT 所有权证明 |

四档私人蛋概率依次为：`[70,24,5,1,0]`、`[55,32,10,2.5,0.5]`、`[40,35,20,4,1]`、`[25,35,30,8,2]`。无付费随机蛋、现金寄售、钱包或链上铸造。

核心伙伴为闪锐 THUNDER、焰王 BLAZE、星梦 ORI、芽芽 SPROUT、涟霓 AQUA。每只已有幼体／成长体／觉醒体及安静／开心／困倦三组表情，共 45 个透明角色单元，原生 UI 按等级和心情选取。五档稀有度复用这些素材并改变配色与光效；它们不等于 25 套独立建模或 SSR 专属出场动画。伙伴页的「核心伙伴系列」可预览全部形态；成长主题仍为故事呈现。

## 双端与隐私

- iPhone 承载完整五页、个人计时、孵化、培养、图鉴与融合；Watch 首页直接呈现 iPhone 推导的宠物心情，不再提供 Reset／Move／Push 选择；保留旧版本进行中训练的恢复和结束入口。
- 原始步数、活动分钟、睡眠和心率不上传艺术服务；休养映射与陪伴日记保存在本机。配对同步包含私人完成事件、计划达成日事实、伙伴实例、私人收藏账本，以及心情／原因／来源时间／伙伴外观／成长阶段的轻量投影；另通过独立健康页消息同步步数、活动分钟、最近一晚睡眠和读取时间，供配对 Watch 第二页显示。这些数值不进入表盘共享缓存或艺术服务。
- 自主计时、恢复与活动都可积累私人进度；超额运动不增加有效日，身体读数不影响可流转艺术版本。
- 私人材料／产物与艺术库存完全分开，不能通过融合把健康奖励转换成可交换藏品。
- 演示与个人模式独立。个人模式不开放本机艺术沙盒；真实账号登录、生产库存与远程服务部署尚未接入。
- 原有 12 款艺术档案、已领取版本和旧存档保留，可从图鉴底部「查看旧版艺术档案」查看。原生文件采用原子写入、文件保护与排除备份；损坏存档在重置前保留备份。
- 私人融合通过事件重放处理离线冲突，同一材料只能被一个有效事务消耗。双方离线同时操作同一材料时，合并会保留按时间与事件 ID 排序的优先事务；界面库存以合并后为准。Watch 不提供孵化／融合入口。

## Watch 心情与表盘

在 iPhone 个人模式授权健康读取后，手机根据可用睡眠、活动、个人目标和游戏活力推导开心、困倦、元气或安静状态，通过 WatchConnectivity 发送给 Watch。缺数据或健康记录超过 24 小时会显示等待状态，不把缺失读数当作零；这是游戏表现，不是医疗判断。Watch 第二页显示健康数据；第三页进入「心情来源与演示」可切换不同心情。演示模式中的数值均标记为示例，演示内容不会发送给另一端。

开心与困倦使用两套不同的透明角色姿态，元气、安静和等待结合不同运动方式。进入宠物页、从息屏／低亮度返回前台或轻点宠物时播放两秒回应；减少动态效果开启时静止。降腕、切换后台后不持续动画。

表盘添加方法：长按兼容的表盘 → 编辑 → 复杂功能 → 右下角 → VITAMON → VITAMON 宠物。支持角落、圆形、矩形和单行位置，具体位置取决于表盘；密码锁屏不能叠加自定义宠物。组件静态显示最近心情，轻点打开宠物页；外观会跟随系统表盘的彩色或单色主题。Apple 不提供在任意表盘每次抬腕时强制播放自定义两秒动画的能力，不能将应用内动画宣传为表盘唤醒动画。参考 [Apple 的 complication 说明](https://developer.apple.com/documentation/WidgetKit/Converting-A-ClockKit-App)。

组件与 Watch 通过 App Group 缓存仅共享心情投影，使用文件保护、排除备份并标记隐私敏感显示。刷新由系统调度，可能延迟。真实配对、权限拒绝、后台送达和各种表盘／常亮模式仍需按设备清单验收。

## 验证

```bash
bash scripts/check.sh
bash scripts/render_preview.sh
```

`swift test` 已执行 30 项核心 XCTest，零失败。`scripts/check.sh` 包含 30 项核心检查、8 项存储集成、10 项服务事务检查，以及全部新旧角色心情图片、三阶段单元和 WidgetKit 图片尺寸预算检查。

检查包含原有核心规则、新增周蛋／保底／个体成长／健康度／融合冲突／旧存档迁移检查、存储集成、Mac SDK UI 类型检查、Xcode 工程资源检查和 SQLite 库存事务测试。服务端覆盖身份校验、隐私输入边界、幂等键、库存锁定、双边过户、并发确认、撤销与到期、持有期及频次限制。

预览图片由实际 SwiftUI 托管窗口渲染，设备框为展示。iOS/watchOS 模拟器 SDK 原生构建已通过；真机签名、真机 HealthKit、后台训练恢复、真实配对同步和 TestFlight 仍未验证。见 [设备验收清单](docs/DEVICE_CHECKLIST.md)。

## 原生工程与发布

可使用以下脚本构建并启动原生 iPhone 模拟器应用；打开 Xcode Device Hub 查看已启动设备：

```bash
bash scripts/native_build.sh   # iPhone 与 Watch 模拟器构建
bash scripts/run_ios.sh        # 安装并启动可用的 iPhone 模拟器
```

打开 `OffDuty.xcodeproj`。修改工程源配置后运行 `xcodegen generate`。选择自己的开发团队并配置 iPhone、Watch 与 Widget Extension 三个 Bundle ID；Watch ID 应以手机 ID 为前缀。Watch 和 OffDutyWatchWidgets 必须启用同一 App Group（当前为 `group.com.offduty.companion.watch`，若改名须同步修改 entitlement 与 PetComplicationStore）。分别运行 OffDuty 与 OffDutyWatch scheme。模拟器脚本使用临时 ad-hoc 签名以支持共享容器，无需付费会员；它不能用于真机分发。

用于当前 App Store 上传需要完整 Xcode 26+ 和 iOS/watchOS 26+ SDK。最低运行系统仍为 iOS 17 / watchOS 10。本机 Xcode 27.2 已可用，尚无真机分发签名；账号会员状态没有重新验证。

发布材料仍在 `appstore/`，全部是未提交草稿。V1 新增机制后，必须重新确认健康用途、隐私答案、生产账号及服务数据类型、英语本地化、素材与内容权利和实际双端截图。原生构建与真机验证完成前，不应把 Mac 预览当作可提交包。

```bash
python3 scripts/appstore_preflight.py
python3 scripts/appstore_archive.py --config appstore/release-config.local.json
```

预检查不满足条件时停止；归档脚本尚未验证真实 Xcode 归档路径，不自动上传或发布。目前没有上传构建、提交审核或上架。

## 方案来源与边界

PM 最新要求、概率和交互稿来自同项目《Product Manager》聊天，检索于 2026-11-29。原文快照在 [pm-v1-source.json](docs/design/pm-v1-source.json)，视觉参考在 [pm-v1-reference.png](docs/design/pm-v1-reference.png)。实现验收与剩余依赖见 [V1_IMPLEMENTATION.md](docs/V1_IMPLEMENTATION.md)。

主要源码：`Sources/OffDutyCore/V1Models.swift` 为 V1 规则；`Shared/Services/CompanionStore.swift` 为存储与同步协调；`iPhone/Views` 为五页 SwiftUI；`Watch` 为手表端；`server/app.py` 为本机艺术库存服务。素材生成记录保留于 `docs/design/asset-prompts.json`，旧版开心／困倦姿态记录见 `docs/design/watch-mood-prompts.json`；最新五系三形态与正式图标的完整提示词、素材绝对路径见 `docs/design/vitamon-prompts.json`。

最新品牌消息已通过 ChatGPT 连接读取，快照见 [vitamon-chatgpt-source.json](docs/design/vitamon-chatgpt-source.json)。五系造型与三阶段的具体依据为用户本轮角色图；原图及 Logo 参考保存在 `docs/design/vitamon-pets-reference.png`、`docs/design/vitamon-logo-reference.png`。应用桌面名称、权限说明、界面与商店草稿均改为 VITAMON。工程／Bundle ID／App Group／存档目录保留兼容标识，避免造成已有安装或记录丢失。

健康第二页显示 Apple 健康由 iPhone 读取的三个数值，区分真实、示例、缺失与过期；历史读数超过一天仍可查看并提示刷新，宠物心情则回到等待。WatchConnectivity 由系统管理排队和 application context，可能缓存健康页消息。应用不将该消息写入 App Group 或任何艺术库存，表盘只读取心情投影。

## 真机体验（本机配置）

2026-11-29 已使用当前 Apple 账号的 Personal Team 完成三个目标的开发签名，并在 iPhone 14 Pro（iOS 27.0.1）安装 VITAMON，用户已在设备上信任自己的开发证书并成功打开。所选团队同时保存在工程与 `project.yml` 中，重新生成工程不会丢失团队配置。

在 Xcode 打开 `OffDuty.xcodeproj`，选择 OffDuty scheme 与真实 iPhone，点击 Run；手表使用 OffDutyWatch scheme 与已在 Device Hub 配对的真实 Apple Watch。工程内部名称保留 OffDuty，设备显示名称为 VITAMON。Apple Watch Series 12／watchOS 27.0 也已完成 Mac 配对、签名、安装与远程启动，并在真实手表首页观察到 iPhone 来源的非演示心情更新。

免费个人团队的本次描述文件为七天有效；到期后需连接 Mac，重新构建并安装。手机首次启动可能需要在「设置 → 通用 → VPN 与设备管理」信任自己的开发证书。健康权限由用户在 VITAMON 的「连接 Apple 健康」流程自行选择，不应把演示数值当成个人记录。手表与 Mac 的初次配对需要在手表上确认开发者模式与信任。

真机安装记录见 `docs/validation/physical-device-2026-11-29.json`；这不代表后台同步、传感器与完整设备清单均已验收。
