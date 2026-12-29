# Bundled Web UI font

`NotoSansCJKsc-Regular.otf` is a runtime subset of the Simplified Chinese Noto
Sans CJK font. It keeps the upstream SIL Open Font License 1.1; the full license
and copyright notice are in `LICENSE`. The filename is kept stable so an open
page with the previous build can still fetch the same URL after a deployment.
`NotoSansCJKsc-Regular.subset.otf` is an identical compatibility copy for pages
that briefly received the subset URL during the rollout. The current subset is
822,044 bytes / 3,894 characters: every app/demo character plus GB2312 level-1
(3,755 common simplified characters) and printable ASCII. `tool/subset_web_font.py`
regenerates it.

The complete upstream font is 16,437,364 bytes. Loading it before the first frame
was slow and made startup fail whenever the download did not finish on mobile
networks. The previous subset kept all 6,763 GB2312 characters (1,594,676 bytes);
the current one is 822,044 bytes and contains:

- every character in the app source and bundled demo data
- GB2312 level-1 (the 3,755 common simplified characters) for free-form text
- printable ASCII and the symbols used by the UI

Layout features are limited to `ccmp`, `kern` and `liga`; hinting is removed to
reduce size. Rare characters outside this coverage fall back to Flutter's normal
font fallback.

The upstream source is the official Noto CJK release font, not a browser-generated
subset:

- Repository: https://github.com/notofonts/noto-cjk
- Fixed revision: `f8d157532fbfaeda587e826d4cd5b21a49186f7c`
- Font source: https://raw.githubusercontent.com/notofonts/noto-cjk/f8d157532fbfaeda587e826d4cd5b21a49186f7c/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf
- License source: https://raw.githubusercontent.com/notofonts/noto-cjk/f8d157532fbfaeda587e826d4cd5b21a49186f7c/Sans/LICENSE
- Full source size: 16,437,364 bytes
- Full source SHA-256: `2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b`
- Subset SHA-256: `ddb779790055647e252177bf4c90752b88e9fa1931baac102d4f4bebfa1ed223`
- License SHA-256: `6a73f9541c2de74158c0e7cf6b0a58ef774f5a780bf191f2d7ec9cc53efe2bf2`

The subset was generated with `fonttools subset` from the source above: app text +
GB2312 level-1 + ASCII. Reproduce with `python3 tool/subset_web_font.py <source.otf>`. Native apps use system
fonts. The Web app also uses system fonts when the browser supports `TextCluster`
(in Chrome 158 it is off by default); otherwise the Web entry point loads this
subset from the same origin before rendering.
