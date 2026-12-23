"""oddbud 글씨 로고를 만든다: python tool/logo.py

Syne ExtraBold(OFL)의 글자 윤곽을 앱용 경로와 웹용 SVG로 내보낸다.
"""

from pathlib import Path

from fontTools.misc.transform import Transform
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

font = instantiateVariableFont(TTFont("design/fonts/Syne.ttf"), {"wght": 800})
glyphs, cmap, hmtx = font.getGlyphSet(), font.getBestCmap(), font["hmtx"]
unit = font["head"].unitsPerEm
GAP = -4 / 84 * unit  # 글자 사이를 좁힌다.

x, places, bounds = 0, [], BoundsPen(glyphs)
for ch in "oddbud":
    places.append((cmap[ord(ch)], x))
    glyphs[cmap[ord(ch)]].draw(TransformPen(bounds, Transform(1, 0, 0, 1, x, 0)))
    x += hmtx[cmap[ord(ch)]][0] + GAP
left, bottom, right, top = bounds.bounds
K = 100 / (top - bottom)
parts = []
for name, x in places:
    pen = SVGPathPen(glyphs, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
    glyphs[name].draw(TransformPen(pen, Transform(K, 0, 0, -K, (x - left) * K, top * K)))
    parts.append(pen.getCommands())
width, letters = (right - left) * K, "".join(parts)
Path("lib/widgets/logo_path.dart").write_text(
    "// tool/logo.py가 만든 파일. 직접 고치지 않는다.\n"
    f"const logoWidth = {width:.1f};\nconst logoHeight = 100.0;\n"
    f"const logoLetters =\n    '{letters}';\n",
    encoding="utf-8", newline="\n")
Path("web/icons/logo.svg").write_text(
    f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width:.1f} 100"><path fill="#fff" d="{letters}"/></svg>',
    encoding="utf-8", newline="\n")
print(round(width, 1), len(letters), set(c for c in letters if c.isalpha()))
