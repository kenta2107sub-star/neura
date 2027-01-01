#!/usr/bin/env python3
"""用語と記事の絵に使う Lucide の線画を、Swift のデータに変える。

使い方:
    python3 ios/tools/generate_glyphs.py <lucide の icons フォルダ>
        絵の対応表が使う絵だけを読み、GlyphShapes.swift を作り直す
    python3 ios/tools/generate_glyphs.py --check
        対応表が使う絵が、すべて GlyphShapes.swift にあるかを確かめる（lucide は要らない）

lucide は https://github.com/lucide-icons/lucide（使った版は LUCIDE）。
曲線や円弧は、始点・直線・3次曲線・閉じる、の4種類に直す。アプリの側では座標を読むだけで済む。
"""

import math
import re
import sys
from pathlib import Path

LUCIDE = "d12716834ef2abe45c351e72f023ab69b6738fe2"
PICTURES = Path(__file__).resolve().parent.parent / "NeuraCore/Sources/NeuraCore/Pictures"
OUTPUT = PICTURES / "GlyphShapes.swift"
NUMBER = re.compile(r"[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?")
# 円弧の印は1文字で、次の数と続けて書かれることがある
FLAG = re.compile(r"[01]")
KAPPA = 4 / 3 * (math.sqrt(2) - 1)


def used_names():
    """対応表に書かれた絵の名前。`g("bot")` か `gs("bot", "mail")` の形だけを読む。"""
    names = set()
    for path in sorted(PICTURES.glob("*.swift")):
        if path == OUTPUT:
            continue
        for call in re.findall(r"\bgs?\(([^()]*)\)", path.read_text(encoding="utf-8")):
            names.update(re.findall(r'"([a-z0-9-]+)"', call))
    return sorted(names)


def arc(p0, p1, rx, ry, turn, large, sweep):
    """SVG の円弧を、90度以下の3次曲線に分ける。SVG 1.1 の付録 F.6 の計算。"""
    rx, ry = abs(rx), abs(ry)
    if p0 == p1:
        return []
    if rx == 0 or ry == 0:
        return [("L", p1)]
    phi = math.radians(turn)
    c, s = math.cos(phi), math.sin(phi)
    dx, dy = (p0[0] - p1[0]) / 2, (p0[1] - p1[1]) / 2
    x1, y1 = c * dx + s * dy, -s * dx + c * dy
    fit = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry)
    if fit > 1:
        rx, ry = rx * math.sqrt(fit), ry * math.sqrt(fit)
    under = rx * rx * y1 * y1 + ry * ry * x1 * x1
    k = math.sqrt(max(0, rx * rx * ry * ry - under) / under) * (-1 if large == sweep else 1)
    cx1, cy1 = k * rx * y1 / ry, -k * ry * x1 / rx
    cx = c * cx1 - s * cy1 + (p0[0] + p1[0]) / 2
    cy = s * cx1 + c * cy1 + (p0[1] + p1[1]) / 2
    start = math.atan2((y1 - cy1) / ry, (x1 - cx1) / rx)
    delta = math.atan2((-y1 - cy1) / ry, (-x1 - cx1) / rx) - start
    if sweep and delta < 0:
        delta += 2 * math.pi
    if not sweep and delta > 0:
        delta -= 2 * math.pi
    count = max(1, math.ceil(abs(delta) / (math.pi / 2) - 1e-9))
    part = delta / count
    t = 4 / 3 * math.tan(part / 4)

    def at(a):
        x, y = rx * math.cos(a), ry * math.sin(a)
        return cx + x * c - y * s, cy + x * s + y * c

    def slope(a):
        x, y = -rx * math.sin(a), ry * math.cos(a)
        return x * c - y * s, x * s + y * c

    result = []
    for i in range(count):
        a, b = start + i * part, start + (i + 1) * part
        (ax, ay), (bx, by), (sx, sy), (ex, ey) = at(a), at(b), slope(a), slope(b)
        end = p1 if i == count - 1 else (bx, by)
        result.append(("C", (ax + t * sx, ay + t * sy), (bx - t * ex, by - t * ey), end))
    return result


def outline(d):
    """パスの文字列を、始点（M）・直線（L）・3次曲線（C）・閉じる（Z）に直す。"""
    i, steps = 0, []
    at = start = (0.0, 0.0)
    handle, last, command = None, "", ""

    def read(pattern):
        nonlocal i
        while i < len(d) and d[i] in " ,\n\t":
            i += 1
        found = pattern.match(d, i)
        if not found:
            raise ValueError(f"読めないパス: {d!r} の {i} 文字目")
        i = found.end()
        return float(found.group())

    def point():
        x, y = read(NUMBER), read(NUMBER)
        return (at[0] + x, at[1] + y) if command.islower() else (x, y)

    while True:
        while i < len(d) and d[i] in " ,\n\t":
            i += 1
        if i >= len(d):
            return steps
        if d[i].isalpha():
            command = d[i]
            i += 1
        elif command.upper() == "Z":
            raise ValueError(f"閉じた後に数がある: {d!r}")
        kind, base = command.upper(), at
        relative = command.islower()
        if kind == "M":
            at = start = point()
            steps.append(("M", at))
            command = "l" if relative else "L"
        elif kind == "L":
            at = point()
            steps.append(("L", at))
        elif kind == "H":
            at = (read(NUMBER) + (base[0] if relative else 0), base[1])
            steps.append(("L", at))
        elif kind == "V":
            at = (base[0], read(NUMBER) + (base[1] if relative else 0))
            steps.append(("L", at))
        elif kind in "CS":
            if kind == "C":
                a = point()
            else:
                a = (2 * at[0] - handle[0], 2 * at[1] - handle[1]) if last in "CS" and handle else at
            handle, end = point(), point()
            steps.append(("C", a, handle, end))
            at = end
        elif kind in "QT":
            if kind == "Q":
                q = point()
            else:
                q = (2 * at[0] - handle[0], 2 * at[1] - handle[1]) if last and last in "QT" else at
            handle, end = q, point()
            a = tuple(base[n] + 2 / 3 * (q[n] - base[n]) for n in (0, 1))
            b = tuple(end[n] + 2 / 3 * (q[n] - end[n]) for n in (0, 1))
            steps.append(("C", a, b, end))
            at = end
        elif kind == "A":
            rx, ry, turn = read(NUMBER), read(NUMBER), read(NUMBER)
            large, sweep = read(FLAG) == 1, read(FLAG) == 1
            end = point()
            steps += arc(at, end, rx, ry, turn, large, sweep)
            at = end
        elif kind == "Z":
            steps.append(("Z",))
            at = start
        else:
            raise ValueError(f"対応していない命令 {command}: {d!r}")
        last = kind


def ellipse(cx, cy, rx, ry):
    kx, ky = rx * KAPPA, ry * KAPPA
    return [
        ("M", (cx + rx, cy)),
        ("C", (cx + rx, cy + ky), (cx + kx, cy + ry), (cx, cy + ry)),
        ("C", (cx - kx, cy + ry), (cx - rx, cy + ky), (cx - rx, cy)),
        ("C", (cx - rx, cy - ky), (cx - kx, cy - ry), (cx, cy - ry)),
        ("C", (cx + kx, cy - ry), (cx + rx, cy - ky), (cx + rx, cy)),
        ("Z",),
    ]


def shapes(svg):
    """SVG 1つの中の図形。図形ごとに1つのパスにする。"""
    if "transform" in svg or "<g" in svg:
        raise ValueError("変形やまとめには対応していない")
    result = []
    for kind, body in re.findall(r"<(path|circle|ellipse|rect|line|polyline|polygon)\b([^>]*)>", svg):
        values = dict(re.findall(r'([a-z0-9-]+)="([^"]*)"', body))

        def n(key):
            return float(values.get(key, 0))

        if kind == "path":
            result.append(outline(values["d"]))
        elif kind == "circle":
            result.append(ellipse(n("cx"), n("cy"), n("r"), n("r")))
        elif kind == "ellipse":
            result.append(ellipse(n("cx"), n("cy"), n("rx"), n("ry")))
        elif kind == "rect":
            x, y, w, h = n("x"), n("y"), n("width"), n("height")
            r = min(n("rx") or n("ry"), w / 2, h / 2)
            result.append(outline(
                f"M{x + r} {y}H{x + w - r}A{r} {r} 0 0 1 {x + w} {y + r}V{y + h - r}"
                f"A{r} {r} 0 0 1 {x + w - r} {y + h}H{x + r}A{r} {r} 0 0 1 {x} {y + h - r}"
                f"V{y + r}A{r} {r} 0 0 1 {x + r} {y}Z"))
        elif kind == "line":
            result.append([("M", (n("x1"), n("y1"))), ("L", (n("x2"), n("y2")))])
        else:
            found = [float(v) for v in NUMBER.findall(values["points"])]
            points = list(zip(found[::2], found[1::2]))
            steps = [("M", points[0])] + [("L", p) for p in points[1:]]
            result.append(steps + [("Z",)] if kind == "polygon" else steps)
    return result


def text(steps):
    def number(value):
        # 24の枠を画面いっぱいに広げても、0.1ピクセルしかずれない細かさ
        shown = f"{value:.2f}".rstrip("0").rstrip(".")
        return "0" if shown in ("-0", "") else shown

    return " ".join(
        " ".join([step[0]] + [number(v) for p in step[1:] for v in p]) for step in steps)


def swift(folder):
    lines = [
        "// ios/tools/generate_glyphs.py が作る。手で変えない。",
        f"// Lucide（ISC License、一部は Feather の MIT License）の線画。版は {LUCIDE[:7]}。",
        "// 許諾文は、設定の「このアプリについて」に出す。",
        "",
        "/// 24×24 の枠に描く線画。M は始点、L は直線、C は3次曲線、Z は閉じる。",
        "enum GlyphShapes {",
        "    static let all: [String: [String]] = [",
    ]
    for name in used_names():
        path = folder / f"{name}.svg"
        if not path.is_file():
            raise SystemExit(f"lucide にない絵: {name}")
        lines.append(f'        "{name}": [')
        lines += [f'            "{text(s)}",' for s in shapes(path.read_text(encoding="utf-8"))]
        lines.append("        ],")
    return "\n".join(lines + ["    ]", "}", ""])


def check():
    made = OUTPUT.read_text(encoding="utf-8") if OUTPUT.is_file() else ""
    have, want = set(re.findall(r'^        "([a-z0-9-]+)": \[$', made, re.M)), set(used_names())
    for label, names in (("足りない絵", want - have), ("使っていない絵", have - want)):
        if names:
            print(f"{label}: {', '.join(sorted(names))}")
    if have != want:
        raise SystemExit("generate_glyphs.py を実行し直す")
    print(f"{len(have)}個の絵がそろっている")


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    if sys.argv[1] == "--check":
        return check()
    OUTPUT.write_text(swift(Path(sys.argv[1])), encoding="utf-8")
    check()


if __name__ == "__main__":
    main()
