#!/usr/bin/env python3
"""串行运行现有 Godot，并为每个进程分配独立日志。"""

import argparse
from contextlib import contextmanager
import errno
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time


PROJECT = Path(__file__).resolve().parents[1]
LOG_DIR = Path("/private/tmp") if sys.platform == "darwin" else Path(tempfile.gettempdir())


def find_godot(explicit: str | None = None) -> str:
    if explicit:
        return shutil.which(explicit) or str(Path(explicit).expanduser().resolve())
    steam = Path.home() / (
        "Library/Application Support/Steam/steamapps/common/"
        "Godot Engine/Godot.app/Contents/MacOS/Godot"
    )
    executable = shutil.which("godot") or shutil.which("godot4") or (
        str(steam) if steam.is_file() else None
    )
    if executable is None:
        raise FileNotFoundError("未找到 Godot，请用 --godot 指定已有可执行文件。")
    return executable


@contextmanager
def godot_lock():
    # 锁跟随文件句柄，进程异常退出时系统也会释放。所有项目副本共用同一把锁。
    with (LOG_DIR / "project-card-godot.lock").open("a+b") as lock:
        if os.name == "nt":
            import msvcrt

            lock.seek(0)
            while True:
                try:
                    msvcrt.locking(lock.fileno(), msvcrt.LK_NBLCK, 1)
                    break
                except OSError as exc:
                    if exc.errno != errno.EACCES:
                        raise
                    time.sleep(0.1)
        else:
            import fcntl

            fcntl.flock(lock, fcntl.LOCK_EX)
        yield


def run_godot(executable: str, args: list[str], label: str, stdout=None) -> tuple[int, Path]:
    # “--”之后是传给 GDScript 的参数，不属于 Godot 命令行。
    engine_args = args[:args.index("--")] if "--" in args else args
    if any(arg in ("--path", "--log-file") or arg.startswith(("--path=", "--log-file="))
           for arg in engine_args):
        raise ValueError("项目路径和 Godot 日志由 run_godot 统一分配。")
    with tempfile.NamedTemporaryFile(
        prefix=f"project-card-{label}-", suffix=".log", dir=LOG_DIR, delete=False
    ) as handle:
        log = Path(handle.name)
    command = [executable, "--path", str(PROJECT), "--log-file", str(log), *args]
    with godot_lock():
        result = subprocess.run(
            command, cwd=PROJECT, stdout=stdout,
            stderr=subprocess.STDOUT if stdout is not None else None, check=False,
        )
    return result.returncode, log


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", help="Godot 可执行文件路径")
    parser.add_argument("--check-errors", action="store_true", help="Godot 日志出现脚本错误或导入错误时返回失败")
    parser.add_argument("args", nargs=argparse.REMAINDER, help="用 -- 分隔 Godot 参数")
    options = parser.parse_args()
    args = options.args
    if not args or args[0] != "--":
        parser.error("例如 python3 tools/run_godot.py -- --headless --import")
    try:
        status, log = run_godot(find_godot(options.godot), args[1:], "cli")
    except (OSError, ValueError) as exc:
        parser.exit(1, f"{exc}\n")
    print(f"Godot 日志 {log}")
    if options.check_errors:
        for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
            if line.lstrip().startswith(("SCRIPT ERROR:", "ERROR: Failed loading resource", "ERROR: Error importing")):
                print(line, file=sys.stderr)
                status = status or 1
    return status


if __name__ == "__main__":
    raise SystemExit(main())
