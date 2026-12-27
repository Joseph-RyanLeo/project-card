"""各格图像宽高、模型正投影宽度（厘米）、摆向（弧度）。"""
import json
from pathlib import Path

src = Path(__file__).resolve().parent
out = src.parents[1] / 'assets/props/bone_tribe'
labels = json.loads((src / 'catalog.json').read_text(encoding='utf8'))
# 单格图的比例不等于场景尺寸。小件对照商队，骨堆对照矿脉，大帐对照矿洞。
frames = [
    (372,296,171,0), (497,296,248,-.16), (423,267,169,.58),
    (262,294,114,-.26), (425,262,158,.48), (272,285,137,-.25),
    (425,299,216,.37), (352,316,155,-.47), (316,309,108,.08),
    (493,327,478,.36), (207,314,145,.18), (369,336,241,-.38),
    (425,297,227,.25), (327,298,148,-.15), (437,277,236,-.26),
    (401,303,177,-.32), (396,321,164,-.12), (397,309,168,.61),
    (382,311,351,.24), (268,320,271,-.37), (406,317,290,.53),
    (378,296,220,.07), (315,306,210,.32), (356,312,249,-.82),
    (403,307,136,.17), (375,313,117,.20), (404,294,143,-.21)
]
ids = list(labels)
assert len(ids) == len(frames)
items = [(key[6:],label,0,0,w,w*rh/rw) for (key,label),(rw,rh,w,yaw) in zip(labels.items(),frames)]
angles = {i:row[3] for i,row in enumerate(frames,1)}
revisions = {}

def code(i):
    return ids[i-1]
