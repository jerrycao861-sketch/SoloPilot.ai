# Local font fallback directory (remote fallback disabled)

`flutter_bootstrap.js` sets `fontFallbackBaseUrl` to this same-origin folder so
the web app never requests fallback fonts from Google Fonts CDN.

The bundled `NotoSansCJKsc-Regular.otf` covers every app character plus GB2312
level-1 common simplified characters. On mobile the app first loads the smaller
`NotoSansCJKsc-Mobile.otf` subset and warms the full font in the background.

Self-hosted here:

- `notosanssymbols2/v25/I_uyMoGduATTei9eI8daxVHDyfisHr71-jrBWXPM4Q.woff2`
  (Noto Sans Symbols 2, OFL) — provides the two symbols `✎` / `✦` that are in
  the app source but absent from Noto Sans CJK; it is the first fallback slice
  the engine tries for that family, so no external request is needed.

The default Noto Sans SC / emoji CDN slices are intentionally not mirrored:
the bundled Noto CJK subset now covers every app glyph plus GB2312 level-1, so
the remote fallback can stay closed. Add matching `notosanssc/...` paths here
only if you later need rarer glyphs.
