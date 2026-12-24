#!/usr/bin/env python3
"""画金额数字字体 assets/fonts/PaNumber.ttf：等粗线条的 DIN 风格数字和金额符号，自己画的，可随 App 分发。

  python3 tool/number_font.py

坐标按 1000 一个字宽，y 向上。只有 0-9 和 ¥ , . + - − – : / % 空格，其余字符走系统字体。
"""
import math, os, struct

H = 51  # 半个笔画宽


def arc(cx, cy, r, a, b, n=20):
    return [(cx + r * math.cos(math.radians(a + (b - a) * i / n)), cy + r * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


def curve(p0, p1, p2, n=14):
    return [tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * b + t * t * c for a, b, c in zip(p0, p1, p2)) for t in (i / n for i in range(n + 1))]


def offset(pts, d, closed):
    out, n = [], len(pts)
    for i, (x, y) in enumerate(pts):
        a = pts[i - 1] if closed or i else pts[i]
        b = pts[(i + 1) % n] if closed or i < n - 1 else pts[i]
        dx, dy = b[0] - a[0], b[1] - a[1]
        l = math.hypot(dx, dy) or 1
        out.append((x - dy / l * d, y + dx / l * d))
    return out


def area(p):
    return sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p))) / 2


def cw(p):
    return p if area(p) < 0 else p[::-1]


def stroke(pts, h=H):
    return [cw(offset(pts, h, False) + offset(pts, -h, False)[::-1])]


def loop(pts, h=H):
    a, b = offset(pts, h, True), offset(pts, -h, True)
    outer, inner = (a, b) if abs(area(a)) > abs(area(b)) else (b, a)
    return [cw(outer), cw(inner)[::-1]]


def pill(x0, x1, y0, y1):
    r, c = (x1 - x0) / 2, (x0 + x1) / 2
    top, low = arc(c, y1 - r, r, 0, 180), arc(c, y0 + r, r, 180, 360)
    return top + (low if y1 - y0 > 2 * r + 1 else low[1:-1])


def rect(x0, y0, x1, y1):
    return [[(x0, y0), (x0, y1), (x1, y1), (x1, y0)]]


def poly(*p):
    return [cw(list(p))]


SIX = loop(pill(87, 401, 45, 374)) + poly((257, 712), (370, 712), (205, 368), (103, 400)) + stroke(curve((153, 384), (87, 270), (87, 195)))
GLYPHS = {
    ' ': (240, []),
    '0': (480, loop(pill(89, 391, 45, 667))),
    '1': (480, poly((194, 0), (296, 0), (296, 712), (194, 712), (93, 639), (93, 530), (194, 603))),
    '2': (480, stroke(arc(235, 516, 151, 180, -36, 30) + [(95, 100)]) + poly((32, 0), (438, 0), (438, 102), (166, 102), (135, 130), (55, 130), (32, 102))),
    '3': (480, stroke(arc(220, 516, 151, 174, -90, 30)) + stroke(arc(222, 204, 158, 90, -171, 34)) + rect(173, 314, 235, 414)),
    '4': (480, poly((245, 712), (362, 712), (122, 202), (12, 202)) + rect(12, 107, 468, 202) + rect(308, 0, 410, 407)),
    '5': (480, rect(50, 610, 427, 712) + rect(50, 327, 146, 712) + stroke(arc(240, 284, 152, 155, 0) + arc(240, 197, 152, 0, -172, 24))),
    '6': (480, SIX),
    '7': (480, rect(50, 610, 455, 712) + rect(50, 507, 152, 712) + poly((342, 610), (455, 610), (215, 0), (102, 0))),
    '8': (480, loop(arc(240, 515, 154, 0, 354, 40)) + loop(arc(240, 211, 166, 0, 354, 40))),
    '9': (480, [[(476 - x, 712 - y) for x, y in c] for c in SIX]),
    '¥': (480, poly((-14, 712), (92, 712), (240, 400), (385, 712), (492, 712), (288, 295), (288, 0), (190, 0), (190, 295)) + rect(42, 320, 438, 385) + rect(42, 160, 438, 227)),
    ',': (240, poly((69, -74), (171, 0), (171, 102), (69, 102))),
    '.': (240, rect(69, 0, 171, 102)),
    '+': (600, rect(47, 214, 553, 292) + rect(261, 0, 339, 506)),
    '−': (600, rect(47, 214, 553, 292)),
    '-': (407, rect(53, 226, 354, 328)),
    '–': (500, rect(0, 229, 500, 325)),
    ':': (240, rect(69, 0, 171, 102) + rect(69, 227, 171, 329)),
    '/': (333, poly((8, -6), (85, -6), (325, 718), (248, 718))),
    '%': (519, loop(pill(78, 210, 480, 690), 28) + loop(pill(306, 440, 22, 232), 28) + poly((57, 0), (120, 0), (460, 712), (395, 712))),
}


def build():
    chars = sorted(GLYPHS, key=ord)
    glyphs = [(500, rect(50, 0, 450, 712) + [rect(100, 50, 400, 662)[0][::-1]])] + [GLYPHS[c] for c in chars]
    glyf, loca, hmtx, boxes, most = b'', [0], b'', [], (0, 0)
    for width, contours in glyphs:
        contours = [[(round(x), round(y)) for x, y in c] for c in contours]
        pts = [p for c in contours for p in c]
        box = (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts)) if pts else (0, 0, 0, 0)
        hmtx += struct.pack('>Hh', width, box[0])
        if pts:
            boxes.append(box)
            most = (max(most[0], len(pts)), max(most[1], len(contours)))
            data, n = struct.pack('>h4h', len(contours), *box), -1
            for c in contours:
                n += len(c)
                data += struct.pack('>H', n)
            data += struct.pack('>H', 0) + bytes([0x41]) + bytes([1]) * (len(pts) - 1)  # 0x40：轮廓有重叠
            for k in (0, 1):
                last = 0
                for p in pts:
                    data += struct.pack('>h', p[k] - last)
                    last = p[k]
            glyf += data + b'\0' * (-len(data) % 4)
        loca.append(len(glyf))
    n = len(glyphs)
    x0, y0, x1, y1 = (f(b[i] for b in boxes) for i, f in enumerate((min, min, max, max)))
    segs = [(ord(c), i + 1) for i, c in enumerate(chars)] + [(0xFFFF, 0)]
    k = len(segs)
    e = int(math.log2(k))
    sub = struct.pack('>4H', k * 2, 2 * 2**e, e, 2 * k - 2 * 2**e)
    sub += b''.join(struct.pack('>H', c) for c, _ in segs) + b'\0\0' + b''.join(struct.pack('>H', c) for c, _ in segs)
    sub += b''.join(struct.pack('>H', (g - c) & 0xFFFF if c != 0xFFFF else 1) for c, g in segs) + b'\0\0' * k
    cmap = struct.pack('>HHHHI', 0, 1, 3, 1, 12) + struct.pack('>HHH', 4, len(sub) + 6, 0) + sub
    names = {1: 'PaNumber', 2: 'Bold', 3: 'PaNumber-Bold', 4: 'PaNumber Bold', 5: 'Version 1.0', 6: 'PaNumber-Bold'}
    rec, text = b'', b''
    for i, v in names.items():
        v = v.encode('utf-16-be')
        rec += struct.pack('>6H', 3, 1, 0x409, i, len(v), len(text))
        text += v
    asc, desc = 938, -226
    os2 = struct.pack('>HhHHH10hh10s4I4sHHHhhhHHII', 4, 480, 700, 5, 0, 650, 600, 0, 75, 650, 600, 0, 350, 50, 250, 0, bytes(10), 1, 0, 0, 0, b'PA  ', 0x20, ord(chars[0]), ord(chars[-1]), asc, desc, 0, asc, -desc, 1, 0)
    os2 += struct.pack('>hhHHH', 506, 712, 0, 32, 1)
    tables = {
        b'OS/2': os2,
        b'cmap': cmap,
        b'glyf': glyf,
        b'head': struct.pack('>IIIIHHqqhhhhHHhhh', 0x10000, 0x10000, 0, 0x5F0F3CF5, 3, 1000, 0, 0, x0, y0, x1, y1, 1, 8, 2, 1, 0),
        b'hhea': struct.pack('>IhhhHhhhhhh4hhH', 0x10000, asc, desc, 0, 600, x0, 0, x1, 1, 0, 0, 0, 0, 0, 0, 0, n),
        b'hmtx': hmtx,
        b'loca': b''.join(struct.pack('>I', o) for o in loca),
        b'maxp': struct.pack('>I14H', 0x10000, n, most[0], most[1], 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0),
        b'name': struct.pack('>3H', 0, len(names), 6 + len(rec)) + rec + text,
        b'post': struct.pack('>IIhhIIIII', 0x30000, 0, -100, 50, 0, 0, 0, 0, 0),
    }

    def checksum(d):
        d += b'\0' * (-len(d) % 4)
        return sum(struct.unpack('>%dI' % (len(d) // 4), d)) & 0xFFFFFFFF

    t = len(tables)
    e = int(math.log2(t))
    head = struct.pack('>IHHHH', 0x10000, t, 16 * 2**e, e, 16 * t - 16 * 2**e)
    pos, body, at = 12 + 16 * t, b'', 0
    for tag, d in tables.items():
        if tag == b'head':
            at = pos + len(body) + 8
        head += struct.pack('>4sIII', tag, checksum(d), pos + len(body), len(d))
        body += d + b'\0' * (-len(d) % 4)
    font = head + body
    return font[:at] + struct.pack('>I', (0xB1B0AFBA - checksum(font)) & 0xFFFFFFFF) + font[at + 4:]


if __name__ == '__main__':
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../assets/fonts/PaNumber.ttf')
    with open(path, 'wb') as f:
        f.write(build())
    print(os.path.getsize(path), 'bytes')
