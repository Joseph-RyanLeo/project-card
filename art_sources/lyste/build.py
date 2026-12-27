"""从莉丝忒的分件源文件导出游戏棋子。独立运行，不重建或覆盖精修网格。"""
from pathlib import Path
import sys

import bpy

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
from hero_finish import export_game


if __name__ == '__main__':
    assert bpy.app.background, '请使用独立的 Blender --background 进程'
    bpy.ops.wm.open_mainfile(filepath=str(here / 'lyste.blend'), load_ui=False)
    parts = bpy.context.scene.objects
    # 按场景顺序合并。忽略仅供校准使用的参考图、相机和其他辅助物。
    def meshes(parent):
        return [ob for ob in parts if ob.type == 'MESH' and ob.parent == parent]

    export_game(here, 'lyste', meshes(parts['Hover']), meshes(parts['Plinth']))
