"""흐르는 글씨 로고를 만든다: python tool/logo.py

WindSong(OFL)의 글자 윤곽에 꽃줄기 획을 이어 앱용 경로와 웹용 SVG로 내보낸다.
"""

from pathlib import Path

from fontTools.misc.transform import Transform
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

font = TTFont("design/fonts/WindSong-Regular.ttf")
glyphs, cmap, hmtx = font.getGlyphSet(), font.getBestCmap(), font["hmtx"]
K = 100 / font["head"].unitsPerEm

x, parts = 0, []
for ch in "Bouquet":
    name = cmap[ord(ch)]
    pen = SVGPathPen(glyphs, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
    glyphs[name].draw(TransformPen(pen, Transform(K, 0, 0, -K, x * K + 4, 76)))
    parts.append(pen.getCommands())
    x += hmtx[name][0]
W = x * K
# t 끝에서 뻗어 나와 글자 위로 휘는 줄기, 잎 하나, 봉오리 하나.
stem = "M466 60.5C478 55 487 44 491 29"
leaf = "M482 49.5C492 51 500 47 505 39C495 37 486 41 482 49.5Z"
bx, by = 491, 30
bud = (f"M{bx} {by}C{bx-10} {by-3} {bx-9} {by-15} {bx-4} {by-23}C{bx-1} {by-19} {bx+1} {by-17} {bx+3} {by-16}"
       f"C{bx+5} {by-19} {bx+9} {by-21} {bx+13} {by-22}C{bx+15} {by-11} {bx+10} {by-1} {bx} {by}Z")
width, height = 510, 134
letters = "".join(parts)
Path("lib/widgets/logo_path.dart").write_text(
    "// tool/logo.py가 만든 파일. 직접 고치지 않는다.\n"
    f"const logoWidth = {width:.1f};\nconst logoHeight = {height:.1f};\n"
    f"const logoLetters =\n    '{letters}';\nconst logoStem = '{stem}';\nconst logoLeaf = '{leaf}{bud}';\n",
    encoding="utf-8", newline="\n")
ink = "#151515"
Path("web/icons/logo.svg").write_text(
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width:.1f} {height}"><g fill="{ink}" stroke="{ink}" stroke-linecap="round" stroke-linejoin="round">'
    f'<path d="{letters}" stroke-width="1"/><path d="{stem}" fill="none" stroke-width="1.7"/><path d="{leaf}{bud}" stroke="none"/></g></svg>',
    encoding="utf-8", newline="\n")
print(width, len(letters), set(c for c in letters if c.isalpha()))
