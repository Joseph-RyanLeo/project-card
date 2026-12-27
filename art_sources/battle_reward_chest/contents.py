"""战后箱内陈设。沿用厘米坐标与箱体的顶点涂装。+Z 向上，-Y 朝玩家。"""
from math import cos, pi, sin, tau
from random import Random

from mathutils import Vector as V
from indicators.resource import build as props
from build import box, bulb, disk, hoop, line, prism, rings, rx, ry, rz, sweep, turn

GOLD, HONEY, IVORY = "ffcf38", "de7a1f", "ffed9c"
RUBY, TEAL, BLUE, VIOLET = "ff1749", "15ffbe", "3083ff", "cf44ff"
FRONT = rx(pi/2)
FACE = rx(1.05)  # 宝石的桌面朝前上方，便于正交相机读形
TIERS = ("easy", "hard", "boss")
JUNK = ("fishbone", "boot", "tankard")


def jewel(p, r, tint, rot=FACE, facets=6):
    turn("Jewel", p, [(-r*.79, .6), (-r*.04, r), (.06*r, r), (.54*r, .54*r)],
         tint, facets, rot, style="gem", phase=pi/facets)
    # 一片浅色切面，保留主色和暗色尖底。
    prism("Glint", V(p)+rot@V((-r*.32, r*.22, r*.55)),
          [(r*-.15, 0), (.04*r, r*.17), (.15*r, 0), (0, -r*.15)], .32, "ecffff", 0, rot)


def money(x, y, z, radius, count, rng, bronze=False):
    # 内层硬币保留厚度和压边，只有最顶一枚有凸起印记。
    rot = rz(rng.uniform(-.65, .65))
    palette = ("c57939", "ffa83e", "f8b842") if bronze else ("ee8917", "ffb320", "ffd439")
    for i in range(count):
        level = z + 2.8*i
        pos = (x, y, level)
        turn("Ducat", pos, [(-1.6, radius-.65), (-1.04, radius), (.8, radius), (1.4, radius-.35)],
             rng.choice(palette), 10, rot, style="gold")
    turn("Coin rim", pos, [(1.15, radius-.5), (1.94, radius-.7), (1.94, radius-2), (1, radius-2)],
         "ffd479" if bronze else IVORY, 10, rot, style="gold", closed=True)
    disk((x, y, level+1.64), radius*.48, .9, IVORY, 4, .14, rot, "Mint mark", "gold")


def cushion(tier, version):
    # 托盘自箱底起，前低后高。翻转左右坡向，留出各版主物件的支撑点。
    sign = (-1, 1, 0)[version]
    def surface(x, y):
        return (56, 61, 66)[tier] + .155*y + (.09*sign*x if sign else 3.4-.085*abs(x))

    def edge(a, b, z):
        return [(x, y, z(x, y)) for x, y in
                [(-a+16, -b), (0, -b), (a-16, -b), (a, -b+17), (a, b-17),
                 (a-16, b), (0, b), (-a+16, b), (-a, b-17), (-a, -b+17)]]
    rings("Tufted lining", [edge(52, 28, lambda x, y: 17.02),
          edge(54, 29, lambda x, y: surface(x, y)-4.2), edge(53, 29, surface)],
          ("773629", "163b61", "92204a")[tier], .65)
    return surface


def keepsake(version, top):
    if version == 0:
        # 斜卧的黄铜钥匙，环形柄和两颗钥齿。
        rot = rz(.15) @ ry(.085) @ rx(.82)
        center = V((-32, 4, top(-32, 4)+10))
        hoop(center, 11.6, 3.4, "ffe18d", rot, 12)
        box("Key shaft", center+rot@V((30, 0, 0)), (42, 6, 5), "ffdd81", .88, rot, "gold")
        for x, height in ((38, 11), (48, 15)):
            box("Bit", center+rot@V((x, -height*.45, 0)), (5, height, 5), GOLD, .67, rot, "gold")
    elif version == 1:
        # 红色束口钱袋，叠起布边，金绳垂在前侧。
        p = V((22, 4, top(22, 4)-5))
        turn("Purse", p, [(0, 10), (5, 17), (13, 16), (20, 8), (22, 6), (28, 12), (27, 5)],
             "ce3a39", 10, style="matte")
        for i in range(2):
            hoop(p+V((0, 0, 20+i*2)), 7.7, 1.6, "ffc867", n=10)
        for side in (-1, 1):
            line("Ties", p+V((0, -8, 21)), p+V((5*side, -17, 11+side*3)), 1.5, "ffcb78")
        bulb(p+V((0, -10, 20)), (3.6, 3, 3.1), IVORY)
    else:
        # 旧羊皮卷，缎带和火漆印。
        p = V((-5, 5, top(-5, 5)+7))
        rot = rz(-.29) @ ry(pi/2+.09)
        disk(p, 10, 53, "ffe7ac", 12, .82, rot, "Parchment", "wood")
        for i in (-1, 1):
            disk(p+rot@V((0, 0, i*26.7)), 6.4, 1.1, "ae5934", 12, .22, rot, "Curl")
            disk(p+rot@V((0, 0, i*27.4)), 3.4, .9, "572531", 8, .2, rot, "Hollow")
        disk(p, 10.65, 9, "a2193d", 12, .45, rot, "Ribbon")
        disk(p+V((0, -8, 7)), 7.4, 4, "ff2633", 9, .8, FACE, "Seal")
        disk(p+V((0, -10, 8.3)), 3.8, 1.6, GOLD, 4, .3, FACE, "Signet")


def valuables(version, top):
    x = (-20, 19, -4)[version]
    p = V((x, 5, top(x, 5)+8))
    if version == 0:
        # 翠色大切面，银边托座。
        turn("Mount", p, [(-10, 15), (-2, 20), (.8, 18)], "9ab9d9", 8, FACE, style="metal")
        jewel(p+V((0, -1, 4)), 19, TEAL, FACE, 5)
        jewel((25, -4, top(25, -4)+7), 11, BLUE)
    elif version == 1:
        # 横向展翼的红石勋章。
        for s in (-1, 1):
            prism("Wing", p+V((s*9, 0, 4)), [(s*a, b) for a, b in
                  [(0, -8), (12, -7), (23, 4), (15, 3), (25, 17), (6, 10), (0, 4)]],
                  6, "e4f2ff", .65, FACE, "metal")
        disk(p, 16.4, 9, "f8bd44", 8, 1, FACE, "Rosette", "gold")
        jewel(p+FACE@V((0, 0, 6)), 13.5, RUBY, FACE, 8)
        jewel((-25, 1, top(-25, 1)+6), 10, VIOLET)
    else:
        # 紫晶香水瓶，软木塞和缠金瓶颈。
        rot = ry(.29)
        turn("Flask", p, [(-11, 9), (-7, 15), (4, 16), (10, 7.3), (16, 7.3)],
             "b747ff", 8, rot, style="gem")
        disk(p+rot@V((0, 0, 15)), 9.5, 6, GOLD, 10, .68, rot, "Neck", "gold")
        disk(p+rot@V((0, 0, 20)), 6, 6, "935234", 8, .64, rot, "Cork", "wood")
        disk(p+V((0, -14, 1)), 6.5, 3.6, GOLD, 4, .54, FRONT, "Label", "gold")
        jewel((31, -6, top(31, -6)+5), 11, TEAL)


def regalia(version):
    # 伸缩台脚插在绒托里，开盖后上升 27 厘米。闭盖时最高点避开拱顶内侧。
    x = (-8, 10, -4)[version]
    p = V((x, 1, 80))
    disk((x, 1, 59), 13, 33, "a4471e", 10, .9, name="Socket", style="gold")
    for i in range(5):
        disk((x, 1, 53+i*3.4), 14, 2.9, "ffb832", 12, .54, name="Pedestal bead", style="gold")
    disk((x, 1, 72), 20, 7, HONEY, 12, 1.1, name="Plinth", style="gold")
    if version == 0:
        turn("Velvet cap", p, [(-8, 20), (0, 19), (6, 14), (9, 6)], "bf0e40", 12)
        for z, r in [(-6, 23), (0, 24)]:
            disk(p+V((0, 0, z)), r, 5.4, GOLD, 14, .75, name="Coronet", style="gold")
        # 三枚高低不同的金尖与两个后齿，正中嵌菱形红宝石。
        for a in range(6):
            rot = rz(a*tau/6)
            h = 16 if a in (0, 3) else 11
            q = p+rot@V((0, -19, 0))
            prism("Fleuron", q, [(-12, 0), (-14, 8), (-7, 4), (0, h), (7, 4), (14, 8), (12, -3), (-12, -3)],
                  5, GOLD, .58, rot@FRONT, "gold")
            bulb(q+V((0, 0, h)), (2.3, 2.3, 2.5), IVORY, n=6, style="gold")
            if a in (0, 1, 5):
                jewel(q+rot@V((0, -5, 1)), 8.6 if a == 0 else 4.8, RUBY if not a else BLUE, rot@FRONT, 4)
    elif version == 1:
        # 烈阳徽记，分叉放射轮廓。耀斑置于边缘而不覆盖中间的火欧泊。
        p.z = 78
        points = []
        for i in range(24):
            a = i*pi/12
            r = (33 if i%4==0 else 25) if i%2==0 else 16
            points.append((r*cos(a), r*.77*sin(a)))
        prism("Sun wheel", p, points, 7, GOLD, .6, FACE, "gold")
        hoop(p, 18, 3.4, IVORY, FACE)
        jewel(p+FACE@V((0, 0, 5)), 16, "ff4921", FACE, 8)
    else:
        # 翼座水晶球，金色弧线托住蓝色球面。
        p.z = 79
        for s in (-1, 1):
            for j in range(3):
                prism("Feather", p+V((s*(15+j*3), 2, -9+j*5)),
                      [(s*a, b) for a, b in [(-4, -2), (7, -3), (19, 4+j*2), (21, 10+j*2), (8, 6), (-5, 4)]],
                      6, ("ca6a1e", "f1a931", "ffe15b")[j], .67, FACE, "gold")
        bulb(p+V((0, -3, 2)), (17.4, 16.4, 17.4), "14dfff", n=10, style="gem", name="Sapphire")
        hoop(p, 18.5, 2.55, GOLD, ry(.53)@rx(.62))
        prism("Glint", p+V((-5, -15, 10)), [(-5, 0), (0, 5), (4, 0), (0, -5)], 1, "ffffff", .32, FACE)


def treasure(tier, version):
    rng = Random(2026+10*tier+version)
    with props.part("Hoard"):
        top = cushion(tier, version)
        # 从前沿向后叠高，在主件周围留出空位。计数只用于美术，不读取奖励表。
        for row, y in enumerate((-18, 0, 18)):
            for col in range(6):
                x = (col-2.5)*17.6
                if row != 1 and col in (0, 5):
                    x *= .9
                if tier == 0 and ((col+2*row+version)%4 == 0 or row == 0 and col%2):
                    continue
                if row == 1 and abs(x-(-19, 19, 0)[version]) < 18:
                    continue
                n = (1, 2, 3)[tier] + int(row == 2) + int((col+version)%3 == 0) + (tier if row == 1 else 0)
                if tier == 2 and row == 1 and col in (0, 5):
                    n = 2  # 宝石的锥底压在两枚硬币上，避免币边切进主切面。
                z = top(x, y)
                money(x, y, z, 7.5 if row != 1 and col in (0, 5) else 8.9, n, rng, tier == 0)
        if tier == 0:
            keepsake(version, top)
        elif tier == 1:
            valuables(version, top)
        else:
            for i, x in enumerate((-41, 40)):
                y = (-1, -7)[i]
                jewel((x, y, top(x, y)+12), 14, ((TEAL, VIOLET), (VIOLET, BLUE), (RUBY, VIOLET))[version][i])
            strand = [(x, -20-4*sin(i*.65), top(x, -20)+9.8+1.9*cos(i*.58))
                      for i, x in enumerate(range(-27, 28, 6))]
            sweep("Silk thread", strand, 1.25, "f9cfa1", n=6, sub=1)
            for point in strand:
                bulb(point, (3.4, 3.4, 3.4), "ffe7cf", n=6, style="glaze", name="Pearl")
    if tier == 2:
        with props.part("Prize"):
            regalia(version)
        # 避开上盖内衬的星饰，闭合时收进托盘 6 厘米。
        for obj in props.groups["Prize"][1]:
            obj.location.z -= .06


def fishbone():
    # 左侧张口的大鱼头，实心深眼窝，两侧锥骨与分叉尾鳍。
    bone, edge = "fff4cb", "d5ba84"
    prism("Skull", (-29, 0, 0), [(-17, 3), (-10, 14), (1, 19), (13, 15), (18, 2),
          (11, -13), (-2, -18), (-14, -14), (-5, -5)], 15, bone, 1.4, FRONT)
    for s in (-1, 1):
        disk((-30, s*7.3, 5), 8.5, 2.9, edge, 12, .55, FRONT, "Socket", "matte")
        disk((-30, s*8.5, 5), 6.6, 2.8, "241833", 10, .66, FRONT, "Eye", "matte")
        disk((-32, s*10, 7), 1.95, 1, "f2d9ad", 8, .34, FRONT, "Fleck", "matte")
    sweep("Spine", [(-16, 0, -1), (6, 0, 1), (17, 0, .6), (34, 0, -1)], 3.4, bone, 8)
    for i, x in enumerate((-8, 2, 12, 22)):
        bulb((x, 0, 0), (4.25, 4.3, 4.5), edge, n=7, name="Vertebra")
        for s in (-1, 1):
            h = 17.8-i*2.8
            sweep("Rib", [(x-1, 0, s), (x+1, -1, s*h*.62), (x+5, 0, s*h)],
                  [2.94, 2.48, 1.35], bone, n=7)
    prism("Tail", (34, 0, -1), [(-7, 0), (1, 10), (13, 16), (10, 0), (13, -16), (2, -12)],
          8, bone, .86, FRONT)


def boot():
    # 翘头皮靴，开口鞋筒与鞋底分层，左脚趾磨破，鞋侧有补丁和粗线。
    def oval(x, z, a, b):
        return [(x+a*cos(i*tau/16), b*sin(i*tau/16), z) for i in range(16)]
    leather, dark = "995031", "371f27"
    box("Heel", (18, 0, 3.5), (28, 34, 7), dark, 2.8)
    rings("Split sole", [oval(-4, 1, 39, 18), oval(-5, 8, 40, 19), oval(-4, 9, 38, 18)],
          "241c2a", .94)
    rings("Welt", [oval(-5, 8, 39, 19), oval(-5, 11, 39, 19)], "d99042", .7)
    rings("Last", [oval(-5, 9, 38, 18), oval(-7, 17, 37, 18), oval(-8, 23, 31, 16),
          oval(3, 28, 21, 14), oval(14, 32, 16, 15)], leather, .93)
    rings("Toe", [oval(-28, 10, 16, 15), oval(-28, 19, 16, 15), oval(-26, 24, 11, 11)],
          "743524", 1.55)
    rings("Shaft", [oval(14, 14, 19, 16), oval(11, 30, 17, 16), oval(15, 39, 18, 15),
          oval(14, 47, 17, 15), oval(18, 60, 21, 18)], "81402b", 1.1)
    rings("Turned cuff", [oval(15, 50, 21, 18), oval(17, 62, 24, 21),
          oval(17, 62, 17, 14), oval(15, 50, 15, 11)], "c37c48", 1, "wood", closed=True)
    rings("Dark opening", [oval(17, 59, 17, 14), oval(17, 60.6, 17, 14)], "211725")
    for side in (-1, 1):
        box("Patch", (14, side*15.6, 33), (17, 3, 15), "bc7645", .79, ry(-.31))
        for x in (6, 14, 22):
            line("Thread", (x-1, side*17.2, 37+(x-14)*.31), (x+1, side*17.6, 42+(x-14)*.31),
                 1.04, "ffcd83")
    for i in range(3):
        x, z = -4+i*1.5, 28+i*6.6
        for s in (-1, 1):
            disk((x, s*8, z), 3, 3.7, "cf913a", 8, .42, ry(pi/2), "Eyelet")
            line("Lace", (x-1, s*8, z), (x, -s*8, z+6), 1.45, "f5c583")
    disk((-28, -13.4, 18), 5.2, 2.5, dark, 9, .56, FRONT, "Hole", "matte")
    sweep("Torn flap", [(-40, -5, 8), (-45, -6, 13), (-43, -7, 23)], [2, 2.3, 1.45], "351e1c")


def tankard():
    # 每片桶板独立封边。正面缺两片，顶缘参差，保留能看进杯内的断口。
    steel = "8394a7"
    disk((-7, 0, 3.4), 23.5, 6.8, "865033", 14, .85, name="Bottom", style="wood")
    heights = (56, 54, 56, 55, 51, 54, 56, 55, 43, 53, 26, 37, 57, 54)
    for i, h in enumerate(heights):
        a = i*tau/14
        def plank(z, r, jag=0):
            return [(-7+(r-d)*cos(a+w*.218), (r-d)*sin(a+w*.218), z+w*jag)
                    for w, d in ((-1, 0), (1, 0), (1, 4.3), (-1, 4.3))]
        rings("Stave", [plank(2, 23.5), plank(25, 25), plank(h, 23, (-1)**i*(5 if i in (9, 11, 12) else 1))],
              ("cc844a", "99522b", "b06b33")[i%3], .44, "wood")
    for z, r in [(10, 25.2), (40, 24.9)]:
        # 上部断箍从缺口两侧终止。
        begin, end = (-.97, 4.05) if z > 30 else (0, tau)
        loops = []
        for i in range(24 if z < 30 else 25):
            a = begin+(end-begin)*i/24
            loops.append([(-7+(r+d)*cos(a), (r+d)*sin(a), z+h)
                          for d, h in [(-2, -4), (2, -4), (2, 4), (-2, 4)]])
        rings("Pewter band", loops, steel, .55, "metal", closed=z < 30)
        for a in (-.62, -2.4, -.05):
            bulb((-7+(r+2)*cos(a), (r+2)*sin(a), z), (2.35, 2, 2.25), "d2d9de", n=6, style="metal")
    sweep("Handle", [(14, 0, 44), (33, 0, 44), (39, 0, 33), (37, 0, 23), (31, 0, 15),
          (14, 0, 14)], 5.1, "99623a", 8, "wood")
    for z in (14, 44):
        box("Ferrule", (18, 0, z), (9, 13, 14), steel, 1.4, style="metal")
    prism("Split", (7, -19.8, 28), [(-2, 12), (3, 3), (-.7, -2), (4, -11), (-4, -2), (0, 4)],
          2, "42202a", .12, rz(.54)@FRONT)


def junk(version):
    with props.part("Junk"):
        (fishbone, boot, tankard)[version]()

