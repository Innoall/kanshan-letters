# 看山来信 Figma 素材归档

下载于 2026-11-17（香港时间），用于后续复现。当前仅整理设计与素材。

## 来源与范围

- 用户提供的链接：https://www.figma.com/design/RE4ubB3KDEZf8snPZBvGP8/Untitled?node-id=129-4379&t=UwXojkcXTFdurbPI-0 。该节点对应历史 v5。
- 最终页面：https://www.figma.com/design/RE4ubB3KDEZf8snPZBvGP8/Untitled?node-id=149-9414 。最终视觉参考以此页面的 PDF 导出为准。
- `.fig` 为整个源文件的本地副本，包含 6 个页面：`看山旅行 · UI`、`v2 · 奶白 ins（重新设计）`、`v3 · 暖色点缀 + 真实照片`、`Page 4`、`最终`、`路演 PPT`。
- `assets/` 的 60 张内嵌图片来自整个 `.fig` 文件，包含历史设计所用素材，不能直接视为最终页面的专属素材。
- PDF 仅从 `最终` 页面通过 `File > Export frames to PDF` 导出，设置为 sRGB、High，共 95 页；其中 84 页尺寸为 390 × 844 PDF 点。导出页数对应画板和辅助内容，含不同界面状态。

## 目录

- `source/看山来信-完整设计.fig`：完整设计源文件，40,721,339 字节；ZIP 校验及复制后的 SHA-256 校验通过。
- `source/design-meta.json`：原始导出元数据。
- `source/fonts-used.json`：PDF 字体资源检查结果。PDF 使用 Type3 / FigmaGlyphs，未包含 BaseFont，原设计字体名需在 `.fig` 文字图层核对。
- `assets/`：56 PNG、4 JPEG，共 37,851,867 字节；原图按真实格式补齐扩展名，未改动图像内容。
- `assets/index.json`：每张图片的内部原路径、输出文件、字节数、SHA-256、格式、尺寸及校验状态。
- `assets/contact-sheet.jpg`：60 张图片的编号缩略图总览，顺序与索引一致。
- `screens/最终版-页面参考.pdf`：最终页面的 95 页视觉参考，75,699,870 字节；可正常读取，复制后的 SHA-256 一致。
- `screens/pages-index.json`、`screens/pages-text.txt`：逐页尺寸、文字及 PDF 文件校验信息。
- `screens/final-page-01.png`、`screens/final-page-02.png`：前两页渲染预览，已目视检查。
- `screens/figma-thumbnail.png`：源文件自带缩略图。

## 保留内容

字体二进制文件未单独下载，也未将 PDF 字形资源提取为可安装字体。原始矢量图层、组件、原型连线及交互设定保存在 `.fig` 源文件中，未转成实现代码。PDF 及渲染图用于视觉核对。Chrome 下载目录中的原始 `.fig` 和 `.pdf` 均保留。
