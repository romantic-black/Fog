# 雾港夜班 · 负二层

Godot 4.7 非对称恐怖试玩版 0.2.0。巡夜人沿着废弃候船区的墙摸索，身边只有一簇火苗。听潮客记得这里的形状，却只能在有人发出声音的那一瞬看见他。

[试玩说明](docs/PLAY.txt) · [实测记录](docs/verification.md) · [协作开发](#协作开发)

首次运行时，先用有仓库访问权限的 GitHub 账号克隆工程。

```sh
git clone https://github.com/romantic-black/Fog.git
cd Fog
```

打开 Godot 4.7 stable，导入 [game/project.godot](game/project.godot)，按 F5 启动。场景在运行时生成。

![巡夜人从南闸出发，右手边有一只空瓶](docs/screens/play.png)

## 第一局可以这样试

约朋友开启局域网房间，把巡夜人设为一位，由另一位申请当听潮客。隔着食堂的门站好，先正常走动，再按住 Ctrl 贴墙走，最后按住 V 说一句话。对方应该能分辨声音从哪边来，却无法持续跟踪已经安静的人。

| 墙后的巡夜人在走动 | 相同位置，站定后 |
|---|---|
| ![脚步触发人形回声](docs/screens/echo.png) | ![停步后人形消失](docs/screens/silent.png) |

- 人使用第一人称。F 开合打火机，火苗只照近处。Q 扔瓶，G 放下保险丝，按 E 拾取、开门、合闸、救援或钻进地管。被扑两次会倒地。
- 鬼使用第三人称。环境呈现为墙、门和大件遮挡物的轮廓。按右键凝听，左键沿面朝方向扑抓。身边浓雾越厚，越有机会远扑。天花板入口标有上箭头。
- [平面图](docs/screens/map.png) 上的四间房各有一枚保险丝。将其中三枚送到中央配电间南侧，再到南闸按 E，全队撤离。全部倒地或七分钟到时，鬼胜。
- 顶灯只保护一小片照明区。亮 18 秒，停 36 秒。强光打断扑抓、消散雾气，强制鬼退避。档案室和医务室的顶灯一直坏着。
- 有三条[地管](docs/screens/crawl.png)和四条[顶管](docs/screens/ceiling.png)，出入口固定。按 E 后自动穿行，W 加速，S 放慢。声音会沿路径移动，出口会提前发出金属声。

## 版本和联机

| 版本 | Git 标签 | 提交 |
|---|---|---|
| 原室外渡口 0.1.0 | `v0.1.0` | `8ba9569` |
| 负二层 0.2.0 | `v0.2.0` | `581d8bc` |

独立包和演示视频留在本机 `dist` 目录。两版端口、资源包、存档目录均分开。

室内版使用 UDP 24718。同版本、同一可信局域网内开房，客机填房主的 IPv4 地址。按 V 通话，普通听距约 10 米，听潮客约 15 米，隔墙会缩短。用耳机更容易定位。没有公共匹配、语音加密、房主迁移或中途加入。客机离线由 AI 接管。单人按 Esc 暂停，联机菜单不会冻结其他人。

## 协作开发

`main` 放可试玩的稳定版，`dev` 汇总双方的改动。开始一项工作时，先更新 `dev`，再各自新建分支。下面以调整回声为例，分支名可按任务替换。

```sh
git switch dev
git pull --ff-only
git switch -c feature/echo
```

完成修改并在 Godot 里跑过后，提交相关文件及配套的 `.uid`，用 `git push -u origin HEAD` 推送当前分支。在 GitHub 上创建合并请求时选 **dev** 作为目标分支，写清如何试玩。两人联机验证通过后再从 `dev` 合入 `main`。同时调整场景或输入设置前，先商量好由谁编辑对应文件。

## 工程

用 Godot 4.7 stable 导入 [game/project.godot](game/project.godot) 后按 F5。模型、地图与非音乐音效由程序生成，编辑器里只需加载入口节点。中文界面使用系统字体。

| 脚本 | 内容 |
|---|---|
| [harbor.gd](game/scripts/harbor.gd) | 室内平面、门、灯、管道、物品支撑点、遮挡与寻路。 |
| [round.gd](game/scripts/round.gd) | 房主判定听觉、回声显形、扑抓、强光退避、穿管、救援、回合及同步状态。 |
| [brains.gd](game/scripts/brains.gd) | 听潮客根据带误差的声音记忆决策。巡夜人会在危险时轻步、绕行、投瓶、穿管和救援。 |
| [district.gd](game/scripts/district.gd) 和 [scene.gd](game/scripts/scene.gd) | 人与鬼两套可见场景、第三人称镜头避障、打火机、雾气、回声和管道画面。 |
| [structure.gdshader](game/scripts/structure.gdshader) 和 [imprint.gdshader](game/scripts/imprint.gdshader) | 建筑边缘与可穿透墙体的短暂人形。脚步回声取发声时的姿态，不会追踪静步者。 |
| [session.gd](game/scripts/session.gd) 和 [radio.gd](game/scripts/radio.gd) | 房间、输入、AI 接管、20 Hz 状态同步、按键通话和距离筛选。 |
| [main.gd](game/scripts/main.gd) 和 [interface.gd](game/scripts/interface.gd) | 输入、菜单、简化的操作提示、区域图与结算。 |

## 复测和构建

以下 PowerShell 命令从仓库根目录执行。图形测试会在 tmp 下输出实机截图，联机测试需要 UDP 24718 空闲。

```powershell
$godot = (Get-Command Godot_v4.7-stable_win64_console.exe).Source
New-Item -ItemType Directory -Path tmp -Force | Out-Null
& $godot --path game --headless --script res://tests/sim_test.gd
& $godot --path game --headless --script res://tests/audio_test.gd
& $godot --path game --audio-driver Dummy --script res://tests/flow_test.gd
& $godot --path game --audio-driver Dummy --script res://tests/visual_test.gd
.\tools\test_lan.ps1 -Godot $godot
.\tools\test_lan.ps1 -Godot $godot -Full
.\tools\package.ps1 -Godot $godot
```

打包脚本使用官方 4.7 stable Windows x64 导出模板。若保存在其他位置，给脚本传入 `-Template` 和 `windows_release_x86_64.exe` 的完整路径。发布目录含 [Godot 许可](licenses/GODOT-LICENSE.txt) 和 [第三方声明](licenses/GODOT-COPYRIGHT.txt)。
