# 看山来信音效接入

2026-11-18 按用户提供的《app具体内容设置.docx》下载了 1 首配乐与 8 条音效。没有用其他录音替换指定资源。原始 MP3 保留在 `resources/audio-reference/originals/`；来源、作者、真实下载地址、原版及处理后文件 SHA-256、时长和音量记录在 `resources/audio-reference/manifest.json`。

## 场景匹配

- **小屋配乐 `ambient.m4a`**：Cozy - Cozy Coffee Music，作者 andriih。[指定来源](https://pixabay.com/music/lofi-cozy-cozy-coffee-music-576318/)。保留完整约 2 分 12 秒歌曲，AAC 128 kbps；循环播放，进入时渐入，音量 0.18。页面标有 Content ID Registered，元数据中已保留这一标记。
- **看山归来 `letter.wav`**：New Notification 018，作者 Universfield。[指定来源](https://pixabay.com/sound-effects/film-special-effects-new-notification-018-363746/)。去掉首尾空白后约 0.56 秒，配合归来卡片；另输出 `arrival-notification.caf` 用于 iOS 本地归来到时通知，PCM16、单声道、44100 Hz，时长相同。
- **看山出门 `departure.wav`**：Opening Door，作者 SoundReality。[指定来源](https://pixabay.com/sound-effects/household-opening-door-411632/)。约 1.08 秒，用于成功开始旅行。
- **拆信及交纸条 `paper.wav`**：Rustling Paper，作者 HarpyHarpHarp (Freesound)，上传者 freesound_community。[指定来源](https://pixabay.com/sound-effects/film-special-effects-rustling-paper-46380/)。选取原录音中清楚的一次翻纸声，约 1.6 秒；对应读信、保存小本子回答。
- **陌生来信预留 `stranger.wav`**：Wind Chime (G-003) +，作者 GnoteSoundz (Freesound)，上传者 freesound_community。[指定来源](https://pixabay.com/sound-effects/film-special-effects-wind-chime-g-003-89307/)。约 2.16 秒。当前没有真实陌生用户传信，这条仅保留资源，没有伪造陌生人消息来触发。
- **解锁和换装 `sparkle.wav`**：Shine 11，作者 BenKirb。[指定来源](https://pixabay.com/sound-effects/film-special-effects-shine-11-268907/)。约 2.06 秒，保留原有轻亮音色；确认换装或首次解锁地区时播放，浏览预览不反复播放。
- **看山回复 `reply.wav`**：Bubble Pop，作者 Universfield。[指定来源](https://pixabay.com/sound-effects/film-special-effects-bubble-pop-293342/)。约 0.28 秒，新增角色回复时播放，历史消息恢复不触发。
- **发送消息 `send.wav`**：Jug Pop 3，作者 floraphonic。[指定来源](https://pixabay.com/sound-effects/film-special-effects-jug-pop-3-186888/)。约 0.52 秒，仅实际发送成功进入本机消息记录时播放。
- **雪花和签到 `checkin.wav`**：Drop Coin，作者 freesound_gamestudio。[指定来源](https://pixabay.com/sound-effects/film-special-effects-drop-coin-384921/)。约 0.59 秒，签到和领取已完成任务时使用，失败或重复领取不播放。

摸摸和喂食继续使用原有 `pet.wav`、`feed.wav` 原创合成短音效；文档没有给这两种操作指定替换录音。

## 音量与生命周期

导入音效均保留未修改原件，App 内使用单声道 44100 Hz PCM；过响的源录音只衰减，不提升安静录音的电平。边缘添加 25 ms 淡入淡出，以减少点击声。纸张和闪亮录音缩短为适合 UI 反馈的长度。播放器对不同事件采用独立音量，并限制重复点击的播放频率；同一种声音不叠放。

发送与回复至少相隔 0.28 秒；上一段发送声仍在播放时，等其结束再留 30 ms 空隙播放回复。短音效期间将背景音乐轻轻压低，再平滑恢复。关闭声音、重置演示或进入后台时，停止当前音效与待播回复。播放器使用 `.ambient` 音频会话，尊重 iPhone 静音开关；不抢占其他 App 音乐。

## 来源与许可

九条指定资源页面均显示可按 [Pixabay Content License](https://pixabay.com/service/license-summary/) 使用。此摘要允许免费使用和改编，不允许把原素材作为独立音频商品或素材包再分发。App 将音频与实际互动场景结合；原版目录仅是项目本地素材归档。作者名和许可入口均保存在清单，后续发布可从中整理鸣谢。

页面通过 Chrome 的正常 Free download 按钮生成真实 CDN 地址。Chrome 客户端阻止了下载导航，随后用普通 HTTP 请求下载这些已观察的地址；未猜测文件地址、未绕过登录或人机验证。

## 重建

先保留九个原版 MP3，再运行：

```sh
python3 scripts/prepare_imported_audio.py
```

此脚本不联网，使用 macOS `afconvert` 解码并转出 App 文件、通知 CAF 与清单。`scripts/generate_sounds.py` 会识别 `imported-audio-manifest.json`，只重建 pet/feed 等原创备用音，不覆盖已经导入的配乐、归来声和签到声。
