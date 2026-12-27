"""仅在 Blender --factory-startup 后台运行。参数为清单序号，空列表重建全组。"""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
import atelier as A
import bones
import flowers
import frostwork
import royal
import sepulchres
import cemetery
modules = [bones, flowers, frostwork, royal, sepulchres, cemetery]
for i in [int(arg) for arg in sys.argv[sys.argv.index('--')+1:]] or range(1,len(A.items)+1):
    name=A.items[i-1][0]
    A.start(i)
    next(getattr(group,name) for group in modules if hasattr(group,name))()
    A.finish(i)
