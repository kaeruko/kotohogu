from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/ui/story"
SOURCE = OUTPUT / "story_ui_sakura.png"

# 切り出し座標 (left, top, right, bottom)
PARTS = {
    # タイトル
    "title_frame": (15, 10, 716, 248),

    # ボタン
    "button_back": (725, 70, 960, 198),
    "button_skip": (970, 70, 1218, 198),
    "button_sound_on": (1222, 65, 1365, 205),
    "button_sound_off": (1370, 65, 1512, 205),
    "button_prev": (415, 258, 702, 390),
    "button_next": (712, 258, 1015, 390),
    "button_log": (1023, 268, 1260, 385),
    "button_auto": (1270, 268, 1523, 385),

    # ページインジケーター
    "page_indicator": (17, 279, 372, 369),

    # セリフ枠
    "dialogue_frame": (0, 388, 1145, 785),

    # 和風装飾
    "cloud_line_large": (1150, 408, 1520, 502),
    "wave_decoration": (1147, 513, 1536, 581),
    "cloud_gold": (1135, 584, 1380, 695),
    "cloud_line_small": (1380, 598, 1523, 661),

    # 桜・肉球
    "sakura_petal": (1147, 708, 1212, 767),
    "sakura_small": (1217, 705, 1290, 780),
    "sakura_large": (1290, 691, 1390, 785),
    "sakura_mini": (1390, 709, 1450, 773),
    "paw_print": (1452, 700, 1530, 775),

    # 背景・パネル
    "panel_plain": (9, 800, 347, 1003),
    "pattern_cream": (354, 800, 615, 1003),
    "pattern_pink": (619, 798, 872, 1003),
    "pattern_gold": (878, 798, 1118, 1003),

    # コーナー装飾
    "corner_large": (1127, 804, 1318, 991),
    "corner_small": (1333, 804, 1422, 890),
    "sakura_branch": (1170, 800, 1535, 1000),
}

with Image.open(SOURCE) as image:
    if image.size != (1536, 1024):
        raise ValueError(
            f"画像サイズが異なります: {image.size}"
            " / expected: (1536, 1024)"
        )

    if image.mode != "RGBA":
        raise ValueError(
            f"透過PNGではありません: mode={image.mode}"
        )

    if image.getchannel("A").getextrema()[0] == 255:
        raise ValueError("画像に透過領域がありません")

    for name, box in PARTS.items():
        left, top, right, bottom = box

        if not (
            0 <= left < right <= image.width
            and 0 <= top < bottom <= image.height
        ):
            raise ValueError(f"不正な座標: {name}: {box}")

    for name, box in PARTS.items():
        target = OUTPUT / f"{name}.png"
        part = image.crop(box)
        part.save(target)

        print(
            f"完成: {target.name} "
            f"({part.width}x{part.height})"
        )

print(f"分割完了: {len(PARTS)} パーツ")