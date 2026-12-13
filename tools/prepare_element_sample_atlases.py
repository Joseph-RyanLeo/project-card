"""把用户提供的木穿刺、暗连击、水流冲击波 GIF 整理为 Godot 透明图集。

保留原画 RGB 和全部像素位置；只把黑底变透明，不提取或移动主刺。
用法：python3 tools/prepare_element_sample_atlases.py [木GIF 暗GIF [水GIF]]
不传路径时，使用项目中保留的源 GIF 重建。
"""

from pathlib import Path
import shutil
import sys
from typing import Callable

from PIL import Image


ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "assets/effects/hand_drawn"
WOOD_CROPS = [(100, 0, 260, 450), (260, 0, 420, 450), (410, 0, 570, 450)]
DARK_CROPS = [(65, 45, 289, 245)]


def compose_atlas(source: Path, crops: list[tuple], indices: list[int], columns: int,
                  prepare_frame: Callable[[Image.Image, int, int], Image.Image]) -> Image.Image:
    with Image.open(source) as gif:
        width, height = crops[0][2] - crops[0][0], crops[0][3] - crops[0][1]
        cells = [(angle, crop, index) for angle, crop in enumerate(crops) for index in indices]
        atlas = Image.new("RGBA", (width * columns, height * ((len(cells) + columns - 1) // columns)))
        for cell, (angle, crop, index) in enumerate(cells):
            gif.seek(index)
            frame = gif.convert("RGBA").crop(crop)
            atlas.paste(prepare_frame(frame, angle, index), ((cell % columns) * width, (cell // columns) * height))
    return atlas


def make_atlas(source: Path, name: str, crops: list[tuple], indices: list[int], columns: int, black_to_alpha: bool = True) -> None:
    saved_source = OUTPUT / "source" / f"{name}.gif"
    saved_source.parent.mkdir(parents=True, exist_ok=True)
    if source.resolve() != saved_source.resolve():
        shutil.copy2(source, saved_source)

    def prepare_frame(frame: Image.Image, _angle: int, _index: int) -> Image.Image:
        if black_to_alpha:
            frame.putdata([(r, g, b, 0 if (r, g, b) == (0, 0, 0) else a) for r, g, b, a in frame.getdata()])
        return frame

    atlas = compose_atlas(saved_source, crops, indices, columns, prepare_frame)
    atlas.save(OUTPUT / f"{name}.png")
    width, height = crops[0][2] - crops[0][0], crops[0][3] - crops[0][1]
    with Image.open(saved_source) as gif:
        gif.seek(indices[-1])
        print(f"{name}：{len(crops) * len(indices)}格，单帧{width}×{height}，原帧间隔{gif.info.get('duration', 0)}毫秒")


if __name__ == "__main__":
    sources = [Path(arg) for arg in sys.argv[1:]]
    if not sources:
        sources = [OUTPUT / "source/wood_pierce.gif", OUTPUT / "source/dark_slash.gif", OUTPUT / "source/water_shockwave.gif"]
    if len(sources) not in (2, 3):
        raise SystemExit("请提供木穿刺、暗连击GIF，以及可选的水流冲击波GIF")
    # 木：三行分别保留三个角度版本，每次只选一行。暗：每行只含一击。
    make_atlas(sources[0], "wood_pierce", WOOD_CROPS, list(range(16)), 16)
    make_atlas(sources[1], "dark_slash", DARK_CROPS, list(range(12)), 4)
    if len(sources) == 3:
        # 水原图已经透明，保留完整128×128、全部24帧，不做黑底裁切或重排。
        make_atlas(sources[2], "water_shockwave", [(0, 0, 128, 128)], list(range(24)), 24, black_to_alpha=False)
