# 素材与声音

角色、房屋、家具、服饰、食物、旅行照片及原型视觉来自用户提供的 Figma 文件；走路和摸摸序列帧来自用户提供的两个 ZIP 素材包。原始文件保留在项目根目录与 `resources/figma-reference/`。图片映射与透明内容边界见 `KanshanApp/Resources/Art/mapping.json`。

`scripts/prepare_assets.py` 将 60 张原图生成 61 个语义命名 imageset（含 `character_scarf_red` 别名），保持源图像内容和透明度，并生成不透明的 1024 像素 AppIcon。`room_base` 为 1170×2532 的空冰屋；`room_background` 为 1024×1536 的完整家具场景，两张图都没有角色。三张旅行图片名为 `photo_dali`、`photo_mohe`、`photo_kamakura`，没有以其他照片冒充 `photo_swiss`。

0.1.4 另从最终页面 PDF 提取了 10 个 `ui_icon_*` 矢量图标、`ui_avatar_kanshan` 圆形头像和 `ui_page_background` 渐变光晕背景。`scripts/prepare_ui_assets.py` 可重建这些资源；来源记录见 `Art/ui-reference-manifest.json`，不会覆盖已有 60 张图。

## 动画

- 走路：`Animations/Walk/walk_01.png` 至 `walk_36.png`，36 张 320×320 透明帧，循环 1340ms。第 25–29 帧各 20ms，其余各 40ms，按清单逐帧播放。
- 摸摸：`Animations/Pet/pet_01.png` 至 `pet_32.png`，32 张 320×320 透明帧，每帧 80ms，完整动作 2560ms。单次动作播完回第 1 帧站姿。
- 两组均采用源画布坐标的脚底锚点 `(160,303)`。不要每帧按可见边界重新缩放。各目录保留原始 `animation-manifest.json`，总清单在 `Animations/animation-manifest.json`。
- 68 张动作帧为无服饰的完整角色。0.1.4 在穿衣时直接使用原稿配套全身图并保留整体步态／摸摸反馈，衣柜与小屋共用归一画布；未穿衣时继续原始多帧。素材未提供逐帧精确形变的服饰层。

## 声音

0.1.3 已导入补充文档指定的 Pixabay 配乐和音效，当前来源、场景和处理规则以 [SOUNDS.md](SOUNDS.md) 为准。以下为最初原创备用音说明；重建脚本会保护已导入资源。

`scripts/generate_sounds.py` 使用 Python 标准库原创程序合成，没有下载、采样外部录音或使用语音：`pet.wav` 0.38s、`feed.wav` 0.46s、`letter.wav` 0.66s、`checkin.wav` 0.74s，以及 8s 微弱室内/炉火噪声环境循环 `ambient.wav`。文件位于 `KanshanApp/Resources/Sounds/`，为单声道 22050Hz、16 位 PCM WAV。声音有柔和包络，环境音首尾淡入淡出；刻意保持较小音量，没有归一化到满幅。编码、音量和校验值见同目录 `sound-manifest.json`。

重新生成美术资源需安装 Pillow 的 Python；重新生成声音只需运行 `python3 scripts/generate_sounds.py`。两套脚本均从本地原始输入生成，不修改源文件。
