"""Gemini(Nano Banana 3)로 꽃과 포장지 이미지를 만든다.

    python tool/generate_art.py <저장 폴더> [이름 ...]

키는 GEMINI_API_KEY 환경 변수에서 읽는다. 이미 있는 파일은 다시 만들지 않는다.
"""

import base64
import json
import os
import sys
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

URL = "https://generativelanguage.googleapis.com/v1beta/interactions"
MODEL = "gemini-nano-banana-3"

LOOK = (
    "Photorealistic studio cut-out for a high-end contemporary Seoul florist, "
    "soft diffused daylight from the upper left, true-to-life botanical texture, "
    "slightly muted editorial colour grading, tack sharp, crisp clean edges, "
    "fully transparent background, no drop shadow, no glow, no outline, no text, "
    "no vase, no hands."
)
STEM = (
    "One single cut stem only, seen from the front. The bloom sits in the upper "
    "part of the frame and one slender natural stem runs almost straight down "
    "to the bottom centre edge of the frame. Subject: "
)
WRAP = (
    "An EMPTY florist's bouquet wrap with no flowers inside and NO ribbon, front "
    "view, upright, centred, whole object visible with a small margin. The very "
    "wide open top shows the inside back sheet, the front sheets fold over each "
    "other lower down, everything is gathered into a narrow pinched waist at about "
    "70% of the height, with short paper ends flaring below. Sculptural, "
    "fashion-forward, confidently asymmetric silhouette. Material: "
)
RIBBON = (
    "Only a tied florist's ribbon, nothing else: a short horizontal band as if "
    "wrapped around a narrow bouquet waist, a relaxed hand-tied bow at its centre "
    "and two long loose tails hanging down to different lengths. Front view, "
    "centred, the bow in the upper third of the frame. Material: "
)

FLOWERS = {
    "calla": "a mauve-pink calla lily with a creamy green throat and an elegantly curled spathe",
    "gerbera": "a dusty bubblegum pink gerbera daisy with a near-black centre, facing the viewer",
    "sunflower_noir": "a deep burgundy chocolate sunflower with a dark centre, facing the viewer",
    "lily": "an open white oriental lily with a pale green throat, one bloom and one closed bud",
    "curcuma": "a pink curcuma (Siam tulip) with layered pointed waxy bracts",
    "allium": "a small round purple drumstick allium head on a long thin stem",
    "foxtail": "two arching magenta foxtail grass plumes of different heights",
    "sanguisorba": "a branching sprig of dark wine-red sanguisorba (burnet) bobbles on wiry stems",
    "marigold": "a cluster of three vivid orange calendula blooms at different heights",
    "rose": "a toffee-beige and dusty mauve cappuccino garden rose, fully open ruffled petals",
    "tulip": "an apricot and coral parrot tulip with feathered fringed petals and one long leaf",
    "ranunculus": "a blush peach ranunculus with many tissue-thin layered petals and a small green centre, facing the viewer",
    "anemone": "a white anemone with a jet black centre, facing the viewer",
    "delphinium": "a tall spire of pale icy blue delphinium florets",
    "dahlia": "a large creamy cafe-au-lait dahlia with twisted petals, facing the viewer",
    "anthurium": "a glossy deep magenta anthurium with a dark spadix, facing the viewer at a slight angle",
    "scabiosa": "a smoky lilac scabiosa pincushion flower on a thin wiry stem",
    "fern": "an airy feathery light green asparagus fern plume",
    "eucalyptus": "a branch of silvery blue-green eucalyptus with round leaves",
    "cordyline": "a fan of long narrow dark bronze-purple cordyline leaves arching outward",
}
# 처음 승인받은 세 종류는 리본이 묶인 원본(wrap_*)에서 리본만 지워서 쓴다.
APPROVED = ["stripe", "noir", "organza"]
WRAPS = {
    "plum": "smooth heavy two-tone paper, deep burgundy plum on the outside and pale shell pink on the inside, broad curled edges showing the pink",
    "butter": "layered crinkled handmade mulberry paper in soft butter yellow with raw torn feathery deckled edges",
    "frost": "frosted translucent pearl film with a cool lilac-silver sheen and crisp folded edges",
}
RIBBONS = {
    "ivory": "narrow ivory grosgrain ribbon",
    "cobalt": "very thin cobalt blue satin ribbon",
    "chiffon": "wide soft white chiffon ribbon with frayed raw edges",
    "burgundy": "wide deep burgundy velvet ribbon",
    "gingham": "black and white gingham check cotton ribbon, medium width",
    "silver": "thin metallic silver cord wrapped twice",
}

BARE = (
    "Remove the ribbon completely, including the bow, band and tails. Where it was, "
    "show the same wrap material naturally pinched into a narrow gathered waist. "
    "Keep everything else identical: same position, framing, folds, colours, light."
)
FRONT = (
    "Keep only the FRONT sheets of this bouquet wrap: the front folded panels that "
    "overlap below the opening, the pinched waist and the flared paper ends. "
    "Erase the back sheet and the inside of the opening completely to full "
    "transparency, so flowers can be placed behind the front panels. Do not move, "
    "rescale, recolour or redraw anything that remains: identical position, "
    "framing and lighting."
)

PROMPTS = {k: (STEM + v + ". " + LOOK, "2:3", None) for k, v in FLOWERS.items()}
PROMPTS |= {f"ribbon_{k}": (RIBBON + v + ". " + LOOK, "1:1", None) for k, v in RIBBONS.items()}
PROMPTS |= {f"bare_{k}": (WRAP + v + ". " + LOOK, "4:5", None) for k, v in WRAPS.items()}
# 아래는 다른 이미지를 편집해서 만든다. 세 번째 값이 원본이다.
PROMPTS |= {f"bare_{k}": (BARE, "4:5", f"wrap_{k}") for k in APPROVED}
FRONTS = {f"front_{k}": (FRONT, "4:5", f"bare_{k}") for k in [*APPROVED, *WRAPS]}
PROMPTS |= FRONTS


def generate(name: str, out: Path) -> str:
    path = out / f"{name}.png"
    if path.exists():
        return f"{name}: 이미 있음"
    prompt, ratio, edit = PROMPTS[name]
    parts = [{"type": "text", "text": prompt}]
    if edit:
        source = (out / f"{edit}.png").read_bytes()
        image = base64.b64encode(source).decode()
        parts.insert(0, {"type": "image", "mime_type": "image/png", "data": image})
    body = {
        "model": MODEL,
        "input": parts,
        "response_format": {
            "type": "image",
            "background": "transparent",
            "mime_type": "image/png",
            "aspect_ratio": ratio,
            "image_size": "1K",
        },
    }
    request = urllib.request.Request(
        URL,
        data=json.dumps(body).encode(),
        headers={
            "x-goog-api-key": os.environ["GEMINI_API_KEY"],
            "Content-Type": "application/json",
            "Api-Revision": "2026-05-20",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=240) as response:
            data = json.load(response)
    except urllib.error.HTTPError as e:
        return f"{name}: 실패 {e.code} {e.read()[:300].decode(errors='replace')}"
    except OSError as e:
        return f"{name}: 실패 {e}"
    for step in data.get("steps", []):
        for part in step.get("content") or []:
            if part.get("type") == "image":
                path.write_bytes(base64.b64decode(part["data"]))
                return f"{name}: 완료"
    return f"{name}: 이미지 없음 (status={data.get('status')})"


def main() -> None:
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    names = sys.argv[2:] or list(PROMPTS)
    fronts = [n for n in names if n in FRONTS]
    with ThreadPoolExecutor(5) as pool:
        for batch in ([n for n in names if n not in fronts], fronts):
            for line in pool.map(lambda n: generate(n, out), batch):
                print(line, flush=True)


if __name__ == "__main__":
    main()
