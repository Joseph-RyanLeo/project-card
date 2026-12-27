"""图 8、9 共用的九宫格。图 8 中的包围框中心和尺寸（像素）。"""
from pathlib import Path

src = Path(__file__).resolve().parent
out = src.parents[1] / "assets/props/plants"
reference = [
    ("azure_caps", "蓝斑菇", 257, 172, 345, 293),
    ("lantern_bloom", "金灯花", 750, 169, 374, 303),
    ("violet_shelf", "紫缘层菌", 1255, 175, 384, 281),
    ("curl_fern", "双卷蕨", 263, 490, 388, 278),
    ("star_bloom", "星辉花", 755, 492, 392, 283),
    ("thorn_arch", "荆棘拱门", 1270, 489, 438, 282),
    ("puff_pods", "黄泡荚", 260, 821, 372, 299),
    ("ruby_berries", "红玉果", 753, 826, 413, 272),
    ("twin_pitchers", "双生瓶草", 1252, 812, 356, 330),
]
# 参考图为分格放大的单品。按森林同类的宽度（厘米）定标，保留各格的高宽关系。
widths = [124, 115, 142, 145, 134, 209, 124, 129, 126]
items = [(key, label, x, y, cm, cm * h / w)
         for (key, label, x, y, w, h), cm in zip(reference, widths)]
angles = {}
revisions = {}


def code(i):
    return "plant_" + items[i - 1][0]
