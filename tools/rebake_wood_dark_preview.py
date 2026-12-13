"""从项目源 GIF 重绘调试器的木暗图集。运行 python3 tools/rebake_wood_dark_preview.py。"""

from random import Random

from PIL import Image, ImageChops, ImageDraw, ImageFilter

from prepare_element_sample_atlases import DARK_CROPS, OUTPUT, WOOD_CROPS, compose_atlas


SOURCE = OUTPUT / "source"
BLOCK = 2  # 先在两像素网格绘制，再用最近邻还原图集格的原生尺寸
WOOD = ("#14331e", "#236b36", "#4cd964", "#e6ffc2")
DARK = ("#290f4b", "#5a1fa8", "#b05dff", "#f2e6ff", "#0d0617")


def grid_mask(source: Image.Image, select) -> Image.Image:
    mask = Image.new("L", source.size)
    mask.putdata([255 if select(r, g, b) and a else 0 for r, g, b, a in source.getdata()])
    return mask.reduce(BLOCK).point(lambda coverage: 255 if coverage >= 64 else 0)


def paint(canvas: Image.Image, color: str, mask: Image.Image) -> None:
    canvas.paste(color, (0, 0, *canvas.size), mask)


def silhouette(canvas: Image.Image, mask: Image.Image, outer: str, body: str) -> None:
    paint(canvas, outer, mask.filter(ImageFilter.MaxFilter(3)))
    paint(canvas, body, mask)


def wood_canvas(source: Image.Image, angle: int, frame: int) -> Image.Image:
    mask = grid_mask(source, lambda r, g, b: g >= 32 and g > r and g > b)
    art = Image.new("RGBA", mask.size)
    if 2 <= frame <= 4:
        # 只在每段可见部位填短缺口，保留卡牌遮挡造成的留白。
        for start, end in ((0, 57), (57, 137), (137, 225)):
            band = mask.crop((0, start, mask.width, end))
            closed = band.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
            mask.paste(ImageChops.lighter(band, closed), (0, start))

    if frame in (3, 4):
        # 在原图尖端与刺轴之间补出木刺的肩线，最早点和卡边出口仍使用原画。
        upper = mask.crop((0, 0, mask.width, 57))
        top = upper.getbbox()[1]
        leading = upper.crop((0, top, mask.width, top + 7)).getbbox()
        x = (leading[0] + leading[2]) // 2
        side = -1 if angle == 1 else 1
        draw_mask = ImageDraw.Draw(mask)
        draw_mask.polygon([
            (x, top), (x - side * 2, top + 5), (x - side * 4, top + 12),
            (x - side * 1, top + 11), (x + side * 1, top + 18),
            (x + side * 2, top + 10), (x + side * 4, top + 7),
            (x + side * 2, top + 7),
        ], fill=255)

    if frame < 6:
        silhouette(art, mask, WOOD[0], WOOD[1])
        paint(art, WOOD[2], mask.filter(ImageFilter.MinFilter(3)))
        pixels = mask.load()
        drawing = ImageDraw.Draw(art)
        # 每段单独找脊线，使亮色随源图的尖端、卡边和爆口移动。
        for start, end in ((0, 57), (57, 137), (137, 225)):
            bounds = mask.crop((0, start, mask.width, end)).getbbox()
            if bounds is None:
                continue
            top = bounds[1] + start
            for y in range(top, bounds[3] + start):
                row = [x for x in range(bounds[0], bounds[2]) if pixels[x, y]]
                if len(row) < 2:
                    continue
                x = row[(len(row) - 1) // 2]
                at_tip = y - top < 4 or (frame in (3, 4) and start == 0 and y - top < 11)
                color = WOOD[3] if at_tip else WOOD[2]
                drawing.point((x, y), fill=color)
                if len(row) > 5 and y % 5 < 2:
                    drawing.point((row[-2], y), fill="#9bf08c" if start == 0 else "#76533a")
        if 2 <= frame <= 4:
            edge = mask.crop((0, 49, mask.width, 57)).getbbox()
            if edge is not None:
                x = (edge[0] + edge[2]) // 2
                # 上卡出刺的瞬间只在卡沿迸出几片木屑，纵向落点仍由原画决定。
                for side in (-1, 1):
                    drawing.line([(x + side * 3, 55), (x + side * (6 + frame), 53 - side)], fill=WOOD[0], width=3)
                    drawing.line([(x + side * 3, 55), (x + side * (5 + frame), 53 - side)], fill=WOOD[2], width=1)
                    drawing.point((x + side * 4, 55), fill=WOOD[3])
    else:
        # 保留原碎屑在三个高度的消散方向，用成块颜色衔接到透明。
        paint(art, WOOD[0], mask.filter(ImageFilter.MaxFilter(3)) if frame <= 10 else mask)
        paint(art, WOOD[1], mask)
        if frame <= 11:
            drawing = ImageDraw.Draw(art)
            rng = Random(481 + angle)
            for y in range(mask.height):
                for x in range(mask.width):
                    if mask.getpixel((x, y)) and rng.randrange(6) == 0:
                        drawing.point((x, y), fill=WOOD[2])
    return art.resize(source.size, Image.Resampling.NEAREST)


def dark_canvas(source: Image.Image, _angle: int, frame: int) -> Image.Image:
    flash = frame % 4 < 2
    # 亮紫笔迹就是当击的笔划。旧笔迹留在 F6/F7、F10/F11 的暗紫色阶。
    select = (lambda r, g, b: min(r, g, b) > 200) if flash else (
        lambda r, g, b: r >= 160 and 80 <= g <= 135 and b >= 235
    )
    mask = grid_mask(source, select)
    art = Image.new("RGBA", mask.size)
    if flash:
        silhouette(art, mask, DARK[0], "#ffffff")
        paint(art, "#c88cff", ImageChops.subtract(mask.filter(ImageFilter.MaxFilter(3)), mask))
    else:
        closed = mask.filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
        blade = ImageChops.lighter(mask, closed)
        paint(art, DARK[0], blade.filter(ImageFilter.MaxFilter(5)))
        paint(art, DARK[1], blade.filter(ImageFilter.MaxFilter(3)))
        paint(art, DARK[2], blade)
        core = blade.filter(ImageFilter.MinFilter(3))
        pale = ImageChops.subtract(blade, ImageChops.offset(blade, 0, 1))
        drawing = ImageDraw.Draw(art)
        for y in range(1, blade.height - 1):
            for x in range(1, blade.width - 1):
                if pale.getpixel((x, y)) and (x + y) % 11 < 6:
                    drawing.point((x, y), fill=DARK[3])
        paint(art, DARK[4], core)
    return art.resize(source.size, Image.Resampling.NEAREST)


def main() -> None:
    for name, crops, count, columns, prepare in (
        ("wood_pierce", WOOD_CROPS, 16, 16, wood_canvas),
        ("dark_slash", DARK_CROPS, 12, 4, dark_canvas),
    ):
        atlas = compose_atlas(SOURCE / f"{name}.gif", crops, list(range(count)), columns, prepare)
        if name == "wood_pierce":
            # 末段空帧承接最后一撮碎屑，交由点阵渐隐推进到完全透明。
            for y in range(0, atlas.height, 450):
                last_visible = atlas.crop((13 * 160, y, 14 * 160, y + 450))
                for frame in (14, 15):
                    left = frame * 160
                    if atlas.crop((left, y, left + 160, y + 450)).getbbox() is None:
                        atlas.paste(last_visible, (left, y))
        path = OUTPUT / f"{name}_preview.png"
        atlas.save(path, optimize=True)
        print(f"{path.name} {atlas.width}×{atlas.height}")


if __name__ == "__main__":
    main()
