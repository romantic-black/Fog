# 雾港夜班 · Fogwatch

Godot 4.7 的第一人称非对称恐怖试玩版。一个听潮客在雨夜渡口追踪一至四名巡夜人。过来救你的那个人，可能也把鬼带了过来。

![回潮渡口夜班](docs/screens/title.png)

## 开始试玩

- 本机双击 [Fogwatch.exe](dist/Fogwatch-Win64/Fogwatch.exe)。给朋友时发 [Windows 完整压缩包](dist/Fogwatch-0.1.0-Win64.zip)，解压后运行，保留同目录的 PCK。发行文件在本地生成，Git 仓库只保留工程、文档和测试。
- 首次建议选 **单人试玩 → 安心探路**。从南闸向左，进鱼市场。按 E 开门，绕货架，在后墙附近取保险丝，再回钟楼正面安装。按住 Tab 可以看图。
- 要体验对抗，选巡夜人或听潮客。默认两名巡夜人对一名听潮客。点「巡夜人总数」可设为 1 到 4。每个空位由电脑操控。
- 联机时由一人创建房间，其余人填入房主在同一局域网的 IPv4 地址。端口为 UDP 24717。候船室里可以申请当鬼，等同伴到齐再由房主开始。每局结束可以回候船室换边。
- [中英文试玩说明](docs/PLAY.txt) 包含按键、语音、胜负条件和房间规则。游戏界面以中文为主。

| 现场 | 玩法 |
| --- | --- |
| [巡夜人视角](docs/screens/play.png) | 四栋楼各有一枚保险丝。每人一次带一枚，钟楼收到三枚后，任一人到南闸按 E 即可全队撤离。 |
| [听潮客视角](docs/screens/hunt.png) | 靠近后才能看见人。根据脚步、玻璃、语音等听声追猎。五分钟内击倒所有巡夜人，或阻止他们离港直到超时。 |
| [区域图](docs/screens/map.png) | 四栋楼围着钟楼，两扇卷门加一条外侧通道。隔断、货架、鱼摊和候船椅会改变视线与路线。地图只给静态设施、保险丝初始点和自己的朝向。 |
| [保险丝](docs/screens/fuse.png) | 手电可以烧伤鬼，也会暴露位置。路灯只亮 14 秒。砸灯、扔瓶、关门都能制造声音，让人误判谁去了哪里。 |

## 工程与协作

用 Godot 4.7 stable 导入 [game/project.godot](game/project.godot) 后按 F5。场景在运行时生成，编辑器里只会看到入口节点。无需下载模型、字体或插件。Windows 使用系统中文字体。当前地图为原创的「回潮渡口」，保留雨夜街巷和临时安全点的氛围。没有沿用旧工程的模型、代码、音乐或场景。

| 文件 | 调整内容 |
| --- | --- |
| [harbor.gd](game/scripts/harbor.gd) | 44 米见方的平面、遮挡、道具、门、灯及半米寻路网格。所有位置使用水平 X、Z 坐标。 |
| [round.gd](game/scripts/round.gd) | 房主判定移动、状态、交互和胜负。规则常量、回合状态与同步数据在这里。 |
| [brains.gd](game/scripts/brains.gd) | 听潮客根据带误差的声源记忆和近距离视线决策，巡夜人选物品、救援、开门、反照和脱身。 |
| [district.gd](game/scripts/district.gd)、[scene.gd](game/scripts/scene.gd) | 第一人称镜头、模型、动作、街区、灯、雨和碎片。kit.gd 提供几何体与静态批处理。 |
| [session.gd](game/scripts/session.gd) | ENet 房间、角色归属、客户端输入、约 20 Hz 的房主状态同步、局末回房和掉线接管。 |
| [radio.gd](game/scripts/radio.gd)、[acoustics.gd](game/scripts/acoustics.gd) | 按键通话与三维音效。单声道 PCM 每包约 20 毫秒，房主按距离、隔墙和身份决定转发目标。游戏不写入语音文件。 |
| [main.gd](game/scripts/main.gd)、[interface.gd](game/scripts/interface.gd) | 操作、菜单、连接、地图、交互提示、暂停和结算。 |

默认分支为 main。仓库使用本地 Git 配置，保留 Godot 的 .uid，忽略 .godot、tmp 和 dist。没有关联远程仓库或公开发布。

## 验证与导出

[验证记录](docs/verification.md) 说明了哪些环节已经实测。以下 PowerShell 命令从仓库根目录运行。联机测试需要 UDP 24717 空闲。

```powershell
$godot = (Get-Command Godot_v4.7-stable_win64_console.exe).Source
New-Item -ItemType Directory -Path tmp -Force | Out-Null
& $godot --path game --headless --script res://tests/sim_test.gd
& $godot --path game --headless --script res://tests/flow_test.gd
& $godot --path game --headless --script res://tests/audio_test.gd
.\tools\test_lan.ps1 -Godot $godot
.\tools\test_lan.ps1 -Godot $godot -Full
& $godot --path game --audio-driver Dummy --script res://tests/flow_test.gd
```

最后一条会运行图形界面并把截图放在 tmp。安装了官方 4.7 stable 导出模板的机器可以运行下列打包脚本。模板单独存放时，传入 `-Template` 和 `windows_release_x86_64.exe` 的完整路径。

```powershell
.\tools\package.ps1 -Godot $godot
```

本机这次使用原有的 4.7 Windows x64 通用运行模板。压缩包包含 [Godot 许可](licenses/GODOT-LICENSE.txt) 和 [随引擎分发的第三方声明](licenses/GODOT-COPYRIGHT.txt)。

## 试玩范围

当前版本面向可信局域网。没有 Steam 邀请、公共匹配、语音加密、房主迁移或中途加入。房主退出会结束房间。单人 Esc 可暂停，联机 Esc 只打开菜单。地图只有一层，使用简化碰撞和程序化模型，投掷物遇到墙体或掩体会破碎。
