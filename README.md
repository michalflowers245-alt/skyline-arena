# Skyline Arena

面向单机玩法验证的 Godot 第一人称竞技射击原型。重点测试冲刺、滑铲、攀爬和喷气机动与 Bot 对战的组合。

**项目状态：原型 / 持续开发。** 当前内容不是 Steam 成品，也没有联网对战或 Steamworks 服务。它适合开发者、Godot 学习者和希望试玩单机移动射击原型的人。

English summary: An offline, high-mobility FPS prototype built with Godot 4. It includes a training yard, three playable legends, weapon loadouts and bot skirmishes.

本仓库与账号中的浏览器 FPS 原型 [arena-strike-fps](https://github.com/michalflowers245-alt/arena-strike-fps) 是两个独立项目：前者是 Godot 桌面游戏原型，后者是浏览器游戏。

## 目前可以做什么

- 从主菜单进入机动训练场，练习移动、喷气、目标射击和基础战斗。
- 进入离线竞技场，与 Bot 进行先达到 16 次淘汰的计分对战。
- 选择 Striker、Scout、Bulwark 三种角色；每种角色有不同被动和技能。
- 使用三种武器配置：突击步枪、M4/冲锋枪和精确射手步枪。
- 调整难度、灵敏度、瞄准灵敏度、音量和画质；设置与进度保存在本机。

Bot 和角色外观使用项目自带的程序化模型。场景材质图由项目工具生成，许可范围见 [LICENSE-SCOPE.md](LICENSE-SCOPE.md)。

## 安装和启动

1. 安装 [Godot 4.3 或更高版本](https://godotengine.org/download/) 的 Standard 编辑器版本。
2. 克隆仓库，或从 GitHub 下载 ZIP 并解压。
3. 在 Godot Project Manager 中导入项目根目录的 `project.godot`。
4. 打开项目后按 F6 运行当前场景；按 F5 从主菜单启动。

项目没有额外的联网服务、账号或 API 密钥，也不需要运行 `npm install`、`pip install` 等依赖安装命令。

macOS 安装 Godot 后也可以双击 `打开游戏.command` 启动。它会从系统 PATH 或 `/Applications/Godot.app` 查找 Godot，不依赖作者的本机路径。

命令行启动示例：

    godot --path .

## 验证方式

在 Godot 4.7.2 Standard（macOS arm64）上，本次发布快照已完成无界面编辑器导入，并通过以下检查：

    godot --headless --editor --path . --quit
    godot --headless --path . -s res://scripts/tools/smoke_check.gd
    godot --headless --path . -s res://scripts/tools/ship_smoke.gd
    godot --headless --path . -s res://scripts/tools/autoplay.gd

基础资源检查、计分和设置检查、训练场移动/喷气/滑铲/射击检查均通过。训练场检查退出时 Godot 还输出了对象及资源仍在使用的清理诊断；该次功能断言通过，但退出清理尚未单独定位。以上结果只代表该版本和 macOS 隔离测试副本，不代表其他系统或图形驱动已验收。

## 操作方式

| 操作 | 按键 |
| --- | --- |
| 移动 | W / A / S / D |
| 跳跃；空中喷气 | Space |
| 冲刺 | Shift |
| 滑铲 / 空中制动 | C |
| 角色技能 | Q |
| 开火 / 瞄准 | 鼠标左键 / 右键 |
| 切换武器 | 1 / 2 / 3 |
| 装弹 | R |
| 暂停 / 返回菜单 | Esc |

## 数据和隐私

游戏设置保存到 Godot 的本机 `user://settings.cfg`，进度保存到 `user://progress.cfg`。Godot 会把 `user://` 映射到当前操作系统的应用数据目录；文件不会写入仓库目录。项目目前没有账号系统、联网同步、遥测或远程数据收集。

## 已知范围和限制

- 当前是离线单机原型，Bot 是本机 AI；没有多人联机、组队复活、Steamworks、成就或云存档。
- 训练场和计分竞技场是当前主要模式；商店素材、价格、宣传视频和正式发行包都还没有完成。
- 本仓库不提供已导出的 Windows、macOS 或 Linux 安装包。源码已发布不代表游戏网站或商店已经上线。
- 部分细节仍需在 Godot 编辑器和目标操作系统中进行人工试玩，见 [CHANGELOG.md](CHANGELOG.md) 和 `export/` 下的维护清单。

## 常见问题

**项目打不开或导入失败**

确认使用 Godot 4.3 或更高版本；在 Project Manager 重新导入仓库根目录的 `project.godot`，等待首次资源导入结束后再运行。

**运行时找不到贴图**

先运行 `python3 tools/generate_surface_textures.py` 重新生成六组本地材质，再回 Godot 等待导入完成。脚本只使用 Python 标准库。

**如何报告问题**

请到 [GitHub Issues](https://github.com/michalflowers245-alt/skyline-arena/issues) 提交问题，并附 Godot 版本、操作系统、重现步骤和错误日志。不要附带个人资料、账号凭据或真实业务数据。

## 许可证

原创 GDScript 和项目工具使用 MIT。生成的材质贴图使用 CC0-1.0。第三方模型、HDRI 和音频保留各自许可，不由 MIT 覆盖；详情见 [LICENSE-SCOPE.md](LICENSE-SCOPE.md)、[CREDITS.txt](CREDITS.txt) 和 [ASSET_MANIFEST.md](ASSET_MANIFEST.md)。

## 参考项目

本项目只借鉴了公开的文档组织和项目说明方式，没有复制参考项目的代码、素材或品牌。记录星数、许可证和借鉴点见 [DESIGN_REFERENCES.md](DESIGN_REFERENCES.md)。
