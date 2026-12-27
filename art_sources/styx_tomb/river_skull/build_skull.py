"""后台 Blender -P 运行。沿用本项目墓穴颅骨雕刻和顶点涂装，单独导出河面小件。"""
import sys
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import atelier as tomb
from bones import skull

# 只在当前独立进程注册，既有摆件目录和清单保持原样。
tomb.labels["river_skull"] = "浮颅"
tomb.items.append(("river_skull", "浮颅", 0, 0, 36, 0))
tomb.widths.append(36)
index = len(tomb.items)
tomb.angles[index] = 0
tomb.start(index)
skull(tomb.O)
head = tomb.W.parts[0][0]
decimate = head.modifiers.new("River silhouette", "DECIMATE")
decimate.ratio = min(1, 960 / len(head.data.loop_triangles))
tomb.B.ops.object.modifier_apply(modifier=decimate.name)
tomb.finish(index)
