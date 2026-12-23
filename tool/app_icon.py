"""앱 아이콘과 시작 화면 그림을 만든다.

    python tool/app_icon.py            앱에 적용
    python tool/app_icon.py --preview 파일.png    시안만 비교
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

ART = Path("design/art")
# 적응형 아이콘 전체(108dp)를 이 크기로 그린다.
FULL = 1296
VISIBLE = FULL * 72 // 108

# (꽃, 꽃송이 중심 x, y, 꽃송이 너비, 기울기, 좌우 반전). 좌표는 전체에 대한 비율이고 뒤쪽 꽃부터 적는다.
CHOSEN = "stripe_dark"
ICONS = {
    "stripe": dict(
        background="#C6C8C7", wrap="stripe", box=(0.5, 0.735, 0.74),
        stems=[("calla", .355, .345, .20, -20, True), ("sunflower_noir", .625, .37, .27, 16, False),
               ("gerbera", .475, .47, .33, -3, False)]),
    "noir": dict(
        background="#D9A9B4", wrap="noir", box=(0.5, 0.735, 0.74),
        stems=[("calla", .355, .345, .20, -20, True), ("rose", .635, .375, .27, 16, False),
               ("gerbera", .475, .47, .33, -3, False)]),
    "plum": dict(
        background="#D9C9CA", wrap="plum", box=(0.5, 0.735, 0.74),
        stems=[("anemone", .365, .37, .26, -16, False), ("sunflower_noir", .635, .37, .27, 16, False),
               ("gerbera", .49, .475, .33, -3, False)]),
    "stripe_dark": dict(
        background="#4A1526", wrap="stripe", box=(0.5, 0.735, 0.74),
        stems=[("anemone", .365, .37, .26, -16, False), ("rose", .635, .37, .27, 16, False),
               ("gerbera", .49, .475, .33, -3, False)]),
}
# 꽃송이 아래 끝(사진 높이 비율). 잎이 달린 부분은 뺀다.
HEAD_BOTTOM = {"calla": .37, "gerbera": .42, "sunflower_noir": .36, "rose": .31, "anemone": .42}


def trimmed(name):
    image = Image.open(ART / f"{name}.png").convert("RGBA")
    return image.crop(image.getchannel("A").point(lambda a: 255 * (a > 40)).getbbox())


def place_stem(layer, name, x, y, width, angle, flip):
    image = trimmed(name)
    if flip:
        image = image.transpose(Image.FLIP_LEFT_RIGHT)
    w, h = image.size
    bottom = int(h * HEAD_BOTTOM[name])
    cols = np.where((np.asarray(image)[:bottom, :, 3] > 40).any(0))[0]
    scale = width * FULL / (np.ptp(cols) + 1)
    cx, cy = (cols[0] + cols[-1]) / 2 * scale, bottom / 2 * scale
    image = image.resize((round(w * scale), round(h * scale)), Image.LANCZOS)
    # 꽃송이 중심이 한가운데 오는 넉넉한 판에 놓고 돌린다.
    r = int(max(image.size) * 1.5)
    board = Image.new("RGBA", (2 * r, 2 * r))
    board.paste(image, (round(r - cx), round(r - cy)))
    board = board.rotate(-angle, Image.BICUBIC)
    layer.alpha_composite(shifted(board, round(x * FULL) - r, round(y * FULL) - r))


def shifted(image, x, y):
    out = Image.new("RGBA", (FULL, FULL))
    out.paste(image, (x, y))
    return out


def layers(spec):
    """뒤에서 앞으로: 포장지 뒷면, 꽃들, 포장지 앞자락."""
    x, y, width = spec["box"]

    def wrap(kind):
        image = Image.open(ART / f"{kind}_{spec['wrap']}.png").convert("RGBA")
        w = round(width * FULL * 1.25)
        image = image.resize((w, round(w * image.height / image.width)), Image.LANCZOS)
        return shifted(image, round(x * FULL - w / 2), round(y * FULL - image.height / 2))

    front = wrap("front")
    # 줄기는 포장지 앞자락보다 아래로 내려오지 않는다.
    limit = np.where((np.asarray(front)[..., 3] > 40).any(1))[0][0] + FULL // 3
    stems = []
    for stem in spec["stems"]:
        layer = Image.new("RGBA", (FULL, FULL))
        place_stem(layer, *stem)
        if limit < FULL:
            layer.paste((0, 0, 0, 0), (0, limit, FULL, FULL))
        stems.append(layer)
    return [wrap("bare"), *stems, front]


def bouquet(spec):
    """배경 없는 꽃다발. 아래쪽은 아이콘 밖으로 이어진다."""
    out = Image.new("RGBA", (FULL, FULL))
    for layer in layers(spec):
        out.alpha_composite(layer)
    return out


def monochrome(spec):
    """테마 아이콘용 실루엣. 시스템이 투명도만 보고 색을 입히므로 앞의 꽃 한 송이만 크게 쓴다."""
    solid = lambda layer: layer.getchannel("A").point(lambda a: 255 * (a > 100))
    name, x, y, width = spec["stems"][-1][0], 0.5, 0.42, 0.42
    flower = Image.new("RGBA", (FULL, FULL))
    place_stem(flower, name, x, y, width, 0, False)
    circle = lambda r: [v * FULL for v in (x - r, y - r, x + r, y + r)]
    head = Image.new("L", (FULL, FULL))
    ImageDraw.Draw(head).ellipse(circle(width * 0.56), fill=255)
    head = ImageChops.multiply(head, solid(flower))
    small = FULL // 3
    gap = head.resize((small, small)).filter(ImageFilter.MaxFilter(17)).resize((FULL, FULL), Image.BICUBIC)
    out = ImageChops.lighter(ImageChops.subtract(solid(layers(spec)[-1]), gap), head)
    ImageDraw.Draw(out).ellipse(circle(width * 0.15), fill=0)
    image = Image.new("RGBA", (FULL, FULL), "white")
    image.putalpha(out)
    return image


def splash(spec, k=0.49):
    """꽃다발 전체에 리본을 묶은 그림. 안드로이드 12는 가운데 3분의 2 원 안만 보여 준다."""
    move = lambda x, y: (0.5 + (x - 0.5) * k, 0.5 + (y - 0.675) * k)
    x, y, width = spec["box"]
    small = {**spec, "box": (*move(x, y), width * k),
             "stems": [(n, *move(sx, sy), w * k, a, f) for n, sx, sy, w, a, f in spec["stems"]]}
    out = bouquet(small)
    ribbon = Image.open("assets/ribbons/ivory.webp").convert("RGBA")
    wrap_w = width * k * FULL * 1.25
    wrap_h = wrap_w * 1120 / 895
    w = round(wrap_w * 0.135 * 1.9)
    ribbon = ribbon.resize((w, round(w * ribbon.height / ribbon.width)), Image.LANCZOS)
    cx, cy = move(x, y)
    top = cy * FULL - wrap_h / 2 + wrap_h * 0.670 - ribbon.height * 0.129
    out.alpha_composite(ribbon, (round(cx * FULL - w / 2), round(top)))
    return out


def on_background(layer, color):
    out = Image.new("RGBA", layer.size, color)
    out.alpha_composite(layer)
    return out


def crop_center(image, size):
    d = (image.width - size) // 2
    return image.crop((d, d, d + size, d + size))


def masked(image, shape):
    big = Image.new("L", image.size)
    s = image.width - 1
    draw = ImageDraw.Draw(big)
    if shape == "circle":
        draw.ellipse((0, 0, s, s), fill=255)
    else:
        draw.rounded_rectangle((0, 0, s, s), round(s * 0.23), fill=255)
    image = image.copy()
    image.putalpha(big)
    return image


def preview(path):
    sheet = Image.new("RGBA", (330 * len(ICONS), 560), "white")
    for i, spec in enumerate(ICONS.values()):
        icon = crop_center(on_background(bouquet(spec), spec["background"]), VISIBLE)
        for shape, size, x, y in [("square", 290, 20, 20), ("circle", 130, 20, 340),
                                  ("circle", 72, 170, 340), ("square", 48, 170, 440), ("circle", 48, 240, 440)]:
            image = masked(icon, shape).resize((size, size), Image.LANCZOS)
            sheet.alpha_composite(image, (330 * i + x, y))
    sheet.convert("RGB").save(path)


def save(image, path, size):
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def apply():
    spec = ICONS[CHOSEN]
    res = "android/app/src/main/res"
    front, mono = bouquet(spec), monochrome(spec)
    full = on_background(front, spec["background"])
    square = crop_center(full, VISIBLE)
    rounded = masked(square, "square")
    for name, scale in dict(mdpi=1, hdpi=1.5, xhdpi=2, xxhdpi=3, xxxhdpi=4).items():
        folder = f"{res}/mipmap-{name}"
        save(front, f"{folder}/ic_launcher_foreground.png", round(108 * scale))
        save(mono, f"{folder}/ic_launcher_monochrome.png", round(108 * scale))
        save(rounded, f"{folder}/ic_launcher.png", round(48 * scale))
    save(splash(spec), f"{res}/drawable-xxhdpi/splash_bouquet.png", 864)
    for size in (192, 512):
        save(rounded, f"web/icons/Icon-{size}.png", size)
        save(crop_center(full, FULL * 84 // 108), f"web/icons/Icon-maskable-{size}.png", size)
    # 아이폰은 투명한 모서리를 검게 채우므로 꽉 찬 사각형을 준다.
    save(square.convert("RGB"), "web/icons/apple-touch-icon.png", 180)
    loading = splash(spec)
    loading = loading.crop(loading.getchannel("A").point(lambda a: 255 * (a > 8)).getbbox())
    loading.thumbnail((396, 660), Image.LANCZOS)
    loading.save("web/icons/loading.webp", quality=88)
    print("web 로딩 그림 크기:", loading.size)
    save(rounded, "web/favicon.png", 48)
    # 플레이스토어가 모서리를 직접 둥글게 자른다.
    save(square, "store/play_icon_512.png", 512)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--preview"]:
        preview(sys.argv[2])
    else:
        apply()
