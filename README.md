# 无旗像素（wuqi-pixel）

俯视角像素 ARPG。Godot 4.7.2 工程在 `godot/`，离线素材管线脚本在 `tools/`，原始素材包在 `sources/`（不进 git）。

## 项目必读

改战斗／卡牌／技能／数值前必读：

1. **[`AGENTS.md`](AGENTS.md)** — 必读索引与硬约束摘要  
2. **[`docs/战斗底层必读.md`](docs/战斗底层必读.md)** — 共享血量、AP／手牌、伤害公式、状态、卡牌池、角色技能（**唯一数值口径**）  
3. [`docs/已定设定.md`](docs/已定设定.md) — 已拍板世界观与章节范围  

## 目录结构

```
godot/            Godot 工程（代码 + 游戏内素材）
  scenes/         场景：forest.tscn 2.5D灰松林 / home.tscn 2.5D卡兹的家 / prologue.tscn 序幕大地图 / city.tscn 2.5D洛城
  scripts/        玩法代码（forest.gd / home.gd / battle.gd / city.gd 等）
  assets/         游戏内素材（森林、城市地面与建筑、UI 等）
tools/            离线管线：贴图切分、地面烘焙、建筑拼装、草图
docs/             设计草图
sources/          原始素材包（git 忽略，需要自己保留）
build/            导出的 exe（git 忽略）
archive/          早期网页版原型（已弃用）
```

## 启动

**方式一：编辑器（日常开发推荐）**

用 Godot 4.7.2 打开 `godot/project.godot`，按 F5 运行。默认主场景是灰松林（`forest.tscn`）。

**方式二：命令行直接跑**

PowerShell（Godot 路径按本机实际位置）：

```powershell
$godot = "C:\Users\yorkerxu\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"

# 默认进灰松林
& $godot --path "d:\workspace\wuqi-pixel\godot"

# 指定场景：洛城 / 序幕大地图
& $godot --path "d:\workspace\wuqi-pixel\godot" "res://scenes/city.tscn"
& $godot --path "d:\workspace\wuqi-pixel\godot" "res://scenes/prologue.tscn"
```

## 调试

**截图验收（不手动玩，直接出图）**

`city.gd` 和 `forest.gd` 都内置了 `--screenshot` 分支：启动后跑若干帧，把当前视口存成 PNG 然后退出。

```powershell
# 洛城：存 godot/city_preview.png，--shotat=x,y 指定人物站位（世界坐标）
& $godot --path "d:\workspace\wuqi-pixel\godot" "res://scenes/city.tscn" -- --screenshot --shotat=650,980

# 森林：存 godot/preview.png
& $godot --path "d:\workspace\wuqi-pixel\godot" "res://scenes/forest.tscn" -- --screenshot
```

这些 PNG 已加入 .gitignore，随便生成不会污染仓库。

**改了/新增 PNG 素材后必须重新导入**

```powershell
& $godot --editor --quit --path "d:\workspace\wuqi-pixel\godot"
```

否则运行时用的还是旧缓存（踩过坑）。

## 素材管线（tools/）

素材不直接手改，都是脚本离线生成，改配置后重跑即可：

| 脚本 | 作用 |
| --- | --- |
| `cut_city_tiles.py` | 从八方城市包切 64px 地面贴块 → `assets/city/stone-*.png` |
| `build_city_ground.py` | 烘焙洛城整图地面（街道/广场/小巷分区 + 噪声软边界）→ `assets/city/ground.png` |
| `split_winlu.py` | 把 Winlu A3/A4 图集切成屋顶/墙面独立块 → `tools/winlu_blocks/` |
| `split_winlu_doors.py` | 切门窗 → `tools/winlu_blocks/` |
| `split_winlu_props.py` | 切道具/路灯 → `tools/winlu_blocks/` |
| `compose_winlu_buildings.py` | 用切件拼装建筑（屋顶+墙面+门窗配置表在脚本顶部）→ `assets/city/winlu/` |
| `cut_winlu_props.py` | 裁水井/枯树等单件 → `assets/city/winlu/` |
| `cut_ancient_forest.py` / `build_forest_terrain.py` | 灰松林植被切分 / 地形烘焙 |

**Winlu 建筑改造型**：先跑三个 `split_winlu*.py` 生成 `tools/winlu_blocks/`，再改 `compose_winlu_buildings.py` 里的 SPECS 配置重跑，最后重新导入。

跑脚本用 Python 3（Pillow + numpy）：

```powershell
cd d:\workspace\wuqi-pixel\tools
python build_city_ground.py
```

## 打包导出

导出模板已装在 `C:\Users\yorkerxu\AppData\Roaming\Godot\export_templates\4.7.2.stable\`。

编辑器：`项目 → 导出 → Windows Desktop → 导出项目`，输出到 `build/无旗像素.exe`（约 170MB，含全部素材）。

命令行：

```powershell
& $godot --path "d:\workspace\wuqi-pixel\godot" --export-release "Windows Desktop" "d:\workspace\wuqi-pixel\build\无旗像素.exe"
```

## Git

- 远端：`https://gitee.com/panzer-vor/quantitative-trading.git`
- 忽略：`sources/`（原始素材包）、`build/`（导出物）、运行截图、`tools/winlu_blocks/`（切件中间产物）
- **拉下仓库就能跑**：游戏内素材全部在 `godot/assets/` 里，不依赖 `sources/`；只有要重新生成素材时才需要原始包
