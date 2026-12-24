# Bundled Web UI font

`NotoSansCJKsc-Regular.otf` is the complete Simplified Chinese region font from
the official Noto CJK repository. It is distributed unchanged under the SIL Open
Font License 1.1; the upstream copyright notice and full license are in `LICENSE`.
This is an OTF release font, not a browser-generated subset or a system font.

Embedded copyright: © 2014–2021 Adobe (http://www.adobe.com/).
Embedded version: 2.004. The font contains 65,535 glyphs; its Unicode cmap
includes every character in `匹配模拟授权暂停委托帮我找机会确认报名提交演示成果`.

- Repository: https://github.com/notofonts/noto-cjk
- Fixed revision: `f8d157532fbfaeda587e826d4cd5b21a49186f7c`
- Font source: https://raw.githubusercontent.com/notofonts/noto-cjk/f8d157532fbfaeda587e826d4cd5b21a49186f7c/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf
- License source: https://raw.githubusercontent.com/notofonts/noto-cjk/f8d157532fbfaeda587e826d4cd5b21a49186f7c/Sans/LICENSE
- Font size: 16,437,364 bytes
- Font SHA-256: `2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b`
- License SHA-256: `6a73f9541c2de74158c0e7cf6b0a58ef774f5a780bf191f2d7ec9cc53efe2bf2`

Native apps use system fonts. The Web app also uses system fonts when the browser supports
`TextCluster` (in Chrome 158 it is off by default: `chrome://flags/#enable-experimental-web-platform-features`).
Otherwise the Web entry point loads this font from the same origin before rendering.
