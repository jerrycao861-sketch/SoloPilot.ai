#!/usr/bin/env python3
"""Regenerate the bundled Web UI font.

The previous 1.59 MB subset kept *all* GB2312 characters (6763).  Most of those
never appear in SoloPilot; they cost ~1.1 MB of gzip download before the first
Flutter frame on mobile.  The new subset keeps:

  * every character used by the app source and bundled demo data;
  * GB2312 level-1 (3755 common simplified characters) for free-form replies and
    user text;
  * printable ASCII.

Usage (needs `pip install fonttools`):
  python3 tool/subset_web_font.py [source.otf]

`source.otf` defaults to the current web font (safe to run repeatedly); to add
coverage later, pass the full upstream NotoSansCJKsc-Regular.otf instead.
"""
from __future__ import annotations

import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
WEB_FONT = ROOT / "web/fonts/NotoSansCJKsc-Regular.otf"
COMPAT_FONT = ROOT / "web/fonts/NotoSansCJKsc-Regular.subset.otf"


def gb2312_level1() -> str:
    out = []
    for hi in range(0xB0, 0xD8):
        lo_end = 0xF9 if hi == 0xD7 else 0xFE
        for lo in range(0xA1, lo_end + 1):
            try:
                out.append(bytes([hi, lo]).decode("gb2312"))
            except UnicodeDecodeError:
                pass
    return "".join(out)


def app_text() -> str:
    chunks: list[str] = []
    for base in ("lib", "assets", "web"):
        for f in (ROOT / base).rglob("*"):
            if f.suffix in (".dart", ".json", ".md") and "fonts/" not in str(f):
                chunks.append(f.read_text(errors="ignore"))
    return "".join(chunks)


def main() -> None:
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else WEB_FONT
    chars = set(app_text()) | set(gb2312_level1()) | {chr(i) for i in range(32, 127)}
    cmap = TTFont(src).getBestCmap()
    # Text characters the current bundled font cannot render are already
    # unsupported (emoji etc.); never let them break the subset.
    chars &= {chr(c) for c in cmap}
    opts = subset.Options()
    opts.layout_features = ["ccmp", "kern", "liga"]
    opts.hinting = False
    opts.notdef_outline = True
    opts.name_IDs = ["*"]
    opts.name_languages = ["*"]
    opts.recalc_bounds = True
    font = subset.load_font(str(src), opts)
    sub = subset.Subsetter(options=opts)
    sub.populate(text="".join(sorted(chars)))
    sub.subset(font)
    subset.save_font(font, str(WEB_FONT), opts)
    COMPAT_FONT.write_bytes(WEB_FONT.read_bytes())
    print(f"font: {len(chars)} chars, {WEB_FONT.stat().st_size} bytes (was {src.stat().st_size})")


if __name__ == "__main__":
    main()
