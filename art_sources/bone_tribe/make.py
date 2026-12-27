"""Blender 后台建模。-- 后可给出清单编号。"""
from pathlib import Path
import sys
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
import tribe
from parts import W, prepare
from importlib import import_module

def make(i):
    assert 1 <= i <= len(tribe.items)
    module = import_module(('bones','camp','trade')[(i-1)//9])
    W.setup(i,tribe.code(i))
    prepare()
    getattr(module,tribe.items[i-1][0])()
    W.finish(i,tribe)

if __name__ == '__main__':
    for number in [int(a) for a in sys.argv[sys.argv.index('--')+1:]] or range(1,len(tribe.items)+1):
        make(number)
