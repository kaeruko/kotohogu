from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/ui/story"
SOURCE = OUTPUT / "story_ui_dialogue_parts.png"

PARTS = {
    "nameplate": (65, 65, 975, 283),
    "dialogue_frame": (0, 180, 1774, 825),
}

with Image.open(SOURCE) as image:
    if image.size != (1774, 887):
        raise ValueError(f"Unexpected size: {image.size}")

    if image.mode != "RGBA":
        raise ValueError(f"Unexpected mode: {image.mode}")

    if image.getchannel("A").getextrema()[0] == 255:
        raise ValueError("透過領域がありません")

    # ネームプレートを切り出す
    nameplate = image.crop(PARTS["nameplate"])

    # セリフ枠を切り出す
    dialogue = image.crop(PARTS["dialogue_frame"])

    # 左上に混入するネームプレートを除去
    dialogue.paste(
        (0, 0, 0, 0),
        (0, 0, 1000, 105),
    )

    for name, part in [
        ("nameplate", nameplate),
        ("dialogue_frame", dialogue),
    ]:
        bbox = part.getchannel("A").getbbox()

        if bbox is None:
            raise ValueError(f"Empty asset: {name}")

        part = part.crop(bbox)
        target = OUTPUT / f"{name}.png"
        part.save(target)

        print(f"完成: {target.name} {part.size}")