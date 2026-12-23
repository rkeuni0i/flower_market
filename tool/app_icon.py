"""앱 아이콘과 시작 화면 그림을 만든다: python tool/app_icon.py

로고의 첫 글자 o에서 알리움 한 송이가 피어난다.
"""

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

LILAC = "#8F90A4"
# 적응형 아이콘 전체(108dp)를 이 크기로 그린다. 실제로 보이는 곳은 가운데 72dp다.
FULL = 1296
VISIBLE = FULL * 72 // 108


def letter(size, y):
    """흰 글자 o. y는 글자 중심의 세로 위치 비율이다."""
    font = ImageFont.truetype("design/fonts/Syne.ttf", size)
    font.set_variation_by_axes([800])
    out = Image.new("L", (FULL, FULL))
    l, t, r, b = font.getbbox("o")
    ImageDraw.Draw(out).text((FULL / 2 - (l + r) / 2, FULL * y - (t + b) / 2), "o", font=font, fill=255)
    return out


def flower():
    image = Image.open("design/art/allium.png").convert("RGBA")
    return image.crop(image.getchannel("A").point(lambda a: 255 * (a > 40)).getbbox())


def mark(mono=False):
    """줄기는 o의 구멍으로 들어가고 꽃송이는 글자 위로 올라온다."""
    o = letter(690, 0.625)
    white = Image.new("RGBA", (FULL, FULL), "white")
    f = flower()
    h = 1330
    f = f.resize((round(f.width * h / f.height), h), Image.LANCZOS)
    layer = Image.new("RGBA", (FULL, FULL))
    # 꽃송이의 가로 중심을 글자 중심에 맞춘다.
    head = f.crop((0, 0, f.width, h // 4)).getchannel("A").getbbox()
    layer.paste(f, (round(FULL / 2 - (head[0] + head[2]) / 2), round(FULL * 0.2)))
    # 구멍 아래쪽 줄기는 글자 뒤로 숨는다.
    layer.paste((0, 0, 0, 0), (0, round(FULL * 0.7), FULL, FULL))
    middle = (0, round(FULL * 0.625), FULL, FULL)
    lower = layer.crop(middle)
    lower.putalpha(ImageChops.multiply(lower.getchannel("A"), ImageChops.invert(o.crop(middle))))
    layer.paste(lower, middle)
    if mono:
        white.putalpha(Image.composite(Image.new("L", o.size, 255), o, layer.getchannel("A").point(lambda a: 255 * (a > 100))))
        return white
    white.putalpha(o)
    white.alpha_composite(layer)
    return white


def crop_center(image, size):
    d = (image.width - size) // 2
    return image.crop((d, d, d + size, d + size))


def rounded(image):
    big = Image.new("L", image.size)
    s = image.width - 1
    ImageDraw.Draw(big).rounded_rectangle((0, 0, s, s), round(s * 0.23), fill=255)
    image = image.copy()
    image.putalpha(big)
    return image


def save(image, path, size):
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    image.resize((size, size), Image.LANCZOS).save(path, optimize=True)


def apply():
    res = "android/app/src/main/res"
    front, mono = mark(), mark(mono=True)
    full = Image.new("RGBA", front.size, LILAC)
    full.alpha_composite(front)
    square = crop_center(full, VISIBLE)
    icon = rounded(square)
    for name, scale in dict(mdpi=1, hdpi=1.5, xhdpi=2, xxhdpi=3, xxxhdpi=4).items():
        folder = f"{res}/mipmap-{name}"
        save(front, f"{folder}/ic_launcher_foreground.png", round(108 * scale))
        save(mono, f"{folder}/ic_launcher_monochrome.png", round(108 * scale))
        save(icon, f"{folder}/ic_launcher.png", round(48 * scale))
    save(front, f"{res}/drawable-xxhdpi/splash_mark.png", 864)
    for size in (192, 512):
        save(icon, f"web/icons/Icon-{size}.png", size)
        save(crop_center(full, FULL * 84 // 108), f"web/icons/Icon-maskable-{size}.png", size)
    # 아이폰은 투명한 모서리를 검게 채우므로 꽉 찬 사각형을 준다.
    save(square.convert("RGB"), "web/icons/apple-touch-icon.png", 180)
    save(icon, "web/favicon.png", 48)
    # 플레이스토어가 모서리를 직접 둥글게 자른다.
    save(square, "store/play_icon_512.png", 512)
    loading = flower()
    loading.thumbnail((500, 900), Image.LANCZOS)
    loading.save("web/icons/loading.webp", quality=88)
    print("web 로딩 그림 크기:", loading.size)


if __name__ == "__main__":
    apply()
