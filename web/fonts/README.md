# Bundled Web UI font

`NotoSansCJKsc-Regular.otf` is a runtime subset of the Simplified Chinese Noto
Sans CJK font. It keeps the upstream SIL Open Font License 1.1; the full license
and copyright notice are in `LICENSE`. The filename is kept stable so an open
page with the previous build can still fetch the same URL after a deployment.
`NotoSansCJKsc-Regular.subset.otf` is an identical compatibility copy for pages
that briefly received the subset URL during the rollout. The current full subset
is **821,268 bytes / 3,887 characters**: every app/demo character plus GB2312
level-1 (3,755 common simplified characters) and printable ASCII.

`NotoSansCJKsc-Mobile.otf` is a smaller **185,732 bytes / 994 characters**
app-only subset. Mobile boot loads only this file before the first frame, then
registers the full subset as a separate `fontFamilyFallback` family in the
background once the engine fires `flutter-first-frame`; first frame no longer
waits for the 800 KB+ font. A separate fallback family is required because two
same-weight fonts loaded under the same family do not merge into a glyph union.
`tool/subset_web_font.py` regenerates both files.

The complete upstream font is 16,437,364 bytes. Loading it before the first frame
was slow and made startup fail whenever the download did not finish on mobile
networks. The previous subset kept all 6,763 GB2312 characters (1,594,676 bytes);
the current full subset is 821,268 bytes and the mobile-first subset is 185,732
bytes. They contain:

- every character in the app source and bundled demo data (both files)
- GB2312 level-1 (the 3,755 common simplified characters) for free-form text (full file only)
- printable ASCII and the symbols used by the UI

Layout features are limited to `ccmp`, `kern` and `liga`; hinting is removed to
reduce size. Regenerating from the upstream source restored `≈ / ｜ / ￥ / ［ / ］ /
渲`, which had been dropped by an older app-only scan. The two symbols `✎ / ✦`
are not in the Noto CJK family; they are served by the self-hosted 5.5 KB Noto
Sans Symbols 2 slice in `web/fonts/fallback/notosanssymbols2/v25/`.

Remote font fallback is **closed**: `flutter_bootstrap.js` points
`fontFallbackBaseUrl` at the same-origin `web/fonts/fallback/` directory instead
of Google Fonts CDN, so the page never requests `fonts.gstatic.com`. Only that
one local symbol slice is shipped. Browsers that can lay out text natively
(`TextCluster`, i.e. webparagraph) still skip all bundled CJK fonts and use
PingFang SC / the system sans-serif stack.

The upstream source is the official Noto CJK release font, not a browser-generated
subset:

- Repository: https://github.com/notofonts/noto-cjk
- Fixed revision: `f8d157532fbfaeda587e826d4cd5b21a49186f7c`
- Font source: https://raw.githubusercontent.com/notofonts/noto-cjk/f8d157532fbfaeda587e826d4cd5b21a49186f7c/Sans/OTF/SimplifiedChinese/NotoSansCJKsc-Regular.otf
- License source: https://raw.githubusercontent.com/notofonts/noto-cjk/f8d157532fbfaeda587e826d4cd5b21a49186f7c/Sans/LICENSE
- Full source size: 16,437,364 bytes
- Full source SHA-256: `2c76254f6fc379fddfce0a7e84fb5385bb135d3e399294f6eeb6680d0365b74b`
- Full subset SHA-256: `69ee86058728f70f8f1142477ca92e069dec714f34d4c86008270d8e77ce6462`
- Mobile subset SHA-256: `d39a85b60f8957a9967b2a4994899a6783c08b9a43eedc86c40312eedcf5030c`
- License SHA-256: `6a73f9541c2de74158c0e7cf6b0a58ef774f5a780bf191f2d7ec9cc53efe2bf2`

Both subsets were generated with `fonttools subset` from the source above: app
text + GB2312 level-1 + ASCII (full), and app text + ASCII (mobile-first).
Reproduce with `python3 tool/subset_web_font.py <source.otf>`. Native apps use
system fonts. The Web app uses system fonts whenever the browser supports
`TextCluster` (webparagraph); otherwise the Web entry point loads the mobile
subset before first frame and registers the full subset as a fallback family
afterwards, without relying on any third-party font host.
