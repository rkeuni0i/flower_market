"""적용된 아이콘과 시작 화면을 한 장으로 모은다: python tool/icon_sheet.py"""

from PIL import Image, ImageChops

from app_icon import crop_center, masked

R = "android/app/src/main/res/"
sheet = Image.new("RGBA", (1420, 860), "white")


def put(image, size, x, y):
    sheet.alpha_composite(image.resize((size, size), Image.LANCZOS), (x, y))


square = Image.open("store/play_icon_512.png").convert("RGBA")
put(masked(square, "square"), 400, 30, 30)
put(masked(square, "circle"), 180, 460, 30)
for x, (name, size) in zip((30, 100, 200, 325), [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144)]):
    put(Image.open(R + f"mipmap-{name}/ic_launcher.png").convert("RGBA"), size, x, 480)
mono = Image.open(R + "mipmap-xxxhdpi/ic_launcher_monochrome.png")
for y, back, front in ((240, "#D9E2FF", "#1B2A57"), (450, "#23304F", "#C3D0FF")):
    tile = Image.new("RGBA", mono.size, back)
    ink = Image.new("RGBA", mono.size, front)
    ink.putalpha(mono.getchannel("A"))
    tile.alpha_composite(ink)
    put(masked(crop_center(tile, 288), "circle"), 180, 490, y)
# 안드로이드 12 이상: 가운데 3분의 2 원만 보인다.
art = Image.open(R + "drawable-xxhdpi/splash_bouquet.png").convert("RGBA")
hole = Image.new("L", art.size)
hole.paste(masked(crop_center(art, 576), "circle").getchannel("A"), (144, 144))
cut = art.copy()
cut.putalpha(ImageChops.multiply(art.getchannel("A"), hole))
lost = ImageChops.difference(art.getchannel("A"), cut.getchannel("A"))
print("원 밖에서 잘린 가장 진한 픽셀(0~255):", lost.getextrema()[1])
phone = Image.new("RGBA", (1236, 2676), "#EFEFED")
phone.alpha_composite(cut, (186, 906))
sheet.alpha_composite(phone.resize((370, 801), Image.LANCZOS), (720, 30))
sheet.convert("RGB").crop((0, 0, 1120, 860)).save("design/icon_applied.png")
