"""design/art의 원본을 잘라 앱 이미지(webp)와 위치 정보를 만든다.

    python tool/build_assets.py
"""

from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SRC = Path("design/art")
OUT = Path("assets")


def load(path):
    image = Image.open(path).convert("RGBA")
    return image, np.asarray(image)[..., 3] > 40


def trim(image, mask):
    rows = np.where(mask.sum(1) > 2)[0]
    cols = np.where(mask.sum(0) > 2)[0]
    x0, x1, y0, y1 = cols[0], cols[-1] + 1, rows[0], rows[-1] + 1
    return image.crop((x0, y0, x1, y1)), mask[y0:y1, x0:x1]


def widths(mask):
    return np.array([np.ptp(np.where(r)[0]) + 1 if r.any() else 0 for r in mask])


pool = ThreadPoolExecutor(6)
jobs = []


def save(image, path, longest):
    def run():
        image.thumbnail((longest, longest), Image.LANCZOS)
        path.parent.mkdir(parents=True, exist_ok=True)
        image.save(path, quality=88, method=4)

    jobs.append(pool.submit(run))


# 리본 사진의 매듭 높이와 크기. 길이는 모두 사진 너비에 대한 비율이다.
# crop: 허리 밖으로 튀어나온 띠를 잘라 낼 좌우 경계.
# above: 이 선 위의 둥근 띠를 지우고, band 높이의 띠를 매듭 뒤에 다시 두른다.
RIBBONS = {
    "burgundy": dict(knot=0.21, scale=1.75, crop=(0.15, 0.86)),
    "gingham": dict(knot=0.25, scale=1.65, crop=(0.11, 0.89)),
    "silver": dict(knot=0.175, scale=1.6, crop=(0.16, 0.85)),
    "ivory": dict(knot=0.235, scale=1.9, band=(0.02, 0.12),
                  above=[(0, .24), (.1, .235), (.25, .207), (.42, .2), (.44, .17)]),
    "cobalt": dict(knot=0.26, scale=1.9, band=(0.015, 0.085),
                   above=[(0, .26), (.1, .262), (.25, .232), (.42, .235), (.45, .21)]),
    "chiffon": dict(knot=0.35, scale=1.9, band=(0.05, 0.21),
                    above=[(0, .42), (.12, .39), (.25, .355), (.42, .335), (.44, .29)]),
}


def tidy_ribbon(image, spec):
    w, h = image.size
    alpha = image.getchannel("A")
    draw = ImageDraw.Draw(alpha)
    if "crop" in spec:
        left, right = spec["crop"]
        draw.rectangle((0, 0, left * w, spec["knot"] * w * 2), fill=0)
        draw.rectangle((right * w, 0, w, spec["knot"] * w * 2), fill=0)
        image.putalpha(alpha)
        return image
    edge = spec["above"] + [(1 - x, y) for x, y in reversed(spec["above"])]
    draw.polygon([(0, 0)] + [(x * w, y * w) for x, y in edge] + [(w, 0)], fill=0)
    top, bottom = (int(v * w) for v in spec["band"])
    width = int(w * 1.1 / spec["scale"])
    strip = image.crop(((w - width) // 2, top, (w + width) // 2, bottom))
    band = Image.new("RGBA", image.size)
    for x in range(width):
        # 둥근 허리를 감은 것처럼 가장자리로 갈수록 올라가고 어두워진다.
        t = 2 * x / width - 1
        column = np.asarray(strip.crop((x, 0, x + 1, strip.height))).copy()
        column[..., :3] = (column[..., :3] * (1 - 0.35 * abs(t) ** 3)).astype(np.uint8)
        y = spec["knot"] * w - strip.height / 2 - 0.03 * w * t * t
        band.paste(Image.fromarray(column), ((w - width) // 2 + x, int(y)))
    image.putalpha(alpha)
    band.alpha_composite(image)
    return band


def main():
    lines = ["// tool/build_assets.py가 만든 파일. 직접 고치지 않는다.", ""]
    lines += [
        "/// 꽃 사진 안에서 꽃송이와 줄기 끝의 위치. 모두 사진 크기에 대한 비율이다.",
        "typedef FlowerArt = ({double aspect, double headX, double headY, "
        "double headWidth, double headHeight, double baseX});",
        "/// 포장지 사진에서 묶는 허리의 위치와 너비.",
        "typedef WrapArt = ({double waistX, double waistY, double waistWidth});",
        "typedef RibbonArt = ({double aspect, double knotX, double knotY, double waistScale});",
        "",
        "const flowerArt = <String, FlowerArt>{",
    ]
    for path in sorted(SRC.glob("*.png")):
        name = path.stem
        if name.split("_")[0] in ("wrap", "bare", "front", "ribbon"):
            continue
        image, mask = trim(*load(path))
        h, w = mask.shape
        wide = widths(mask)
        head = np.where(wide > wide.max() * 0.42)[0]
        # 꽃 아래쪽 잎은 꽃송이로 세지 않는다.
        gaps = np.where(np.diff(head) > h * 0.02)[0]
        bottom = head[gaps[0]] if len(gaps) else head[-1]
        bottom = min(bottom, int(h * 0.62))
        cols = np.where(mask[: bottom + 1].any(0))[0]
        base = np.where(mask[-max(6, h // 50) :].any(0))[0].mean()
        lines.append(
            f"  '{name}': (aspect: {w / h:.4f}, headX: {(cols[0] + cols[-1]) / 2 / w:.3f}, "
            f"headY: {bottom / 2 / h:.3f}, headWidth: {(np.ptp(cols) + 1) / w:.3f}, "
            f"headHeight: {(bottom + 1) / h:.3f}, baseX: {base / w:.3f}),"
        )
        save(image, OUT / "flowers" / f"{name}.webp", 900)
    lines += ["};", "", "const wrapArt = <String, WrapArt>{"]
    for path in sorted(SRC.glob("bare_*.png")):
        name = path.stem.removeprefix("bare_")
        image, mask = load(path)
        h, w = mask.shape
        wide = widths(mask)
        lo, hi = int(h * 0.55), int(h * 0.88)
        waist = lo + int(np.argmin(np.where(wide[lo:hi] > 0, wide[lo:hi], w)))
        cols = np.where(mask[waist])[0]
        lines.append(
            f"  '{name}': (waistX: {(cols[0] + cols[-1]) / 2 / w:.3f}, "
            f"waistY: {waist / h:.3f}, waistWidth: {(np.ptp(cols) + 1) / w:.3f}),"
        )
        save(image, OUT / "wraps" / f"{name}.webp", 1120)
        save(load(SRC / f"front_{name}.png")[0], OUT / "wraps" / f"{name}_front.webp", 1120)
    lines += ["};", "", "const ribbonArt = <String, RibbonArt>{"]
    for path in sorted(SRC.glob("ribbon_*.png")):
        name = path.stem.removeprefix("ribbon_")
        image, mask = trim(*load(path))
        spec = RIBBONS[name]
        w, h = image.size
        lines.append(
            f"  '{name}': (aspect: {w / h:.4f}, knotX: 0.500, "
            f"knotY: {spec['knot'] * w / h:.3f}, waistScale: {spec['scale']}),"
        )
        save(tidy_ribbon(image, spec), OUT / "ribbons" / f"{name}.webp", 700)
    lines += ["};", ""]
    Path("lib/models/art_metrics.dart").write_text("\n".join(lines), encoding="utf-8", newline="\n")
    for job in jobs:
        job.result()
    print("\n".join(lines[8:]))


if __name__ == "__main__":
    main()
