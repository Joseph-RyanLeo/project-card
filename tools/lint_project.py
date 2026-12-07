#!/usr/bin/env python3
"""检查 Godot 资源路径、卡牌定义及调参声明。"""

from pathlib import Path
import re
import subprocess


PROJECT = Path(__file__).resolve().parents[1]
UID_TYPES = {".gd", ".gdshader", ".gdshaderinc"}
IMPORT_TYPES = {".png", ".jpg", ".svg", ".wav", ".mp3", ".ttf"}
RUNTIME_DIRS = {"assets", "resources", "scenes", "scripts", "shaders"}
CARD_DIR = Path("resources/cards")
CARD_HEADER = re.compile(r'\bscript_class="CardData"')
CARD_SCRIPT_ID = re.compile(
    r'^\[ext_resource[^\n]*\bpath="res://scripts/data/card_data\.gd"[^\n]*\bid="([^"]+)"',
    re.MULTILINE,
)
RESOURCE_SCRIPT = re.compile(r'^script\s*=\s*ExtResource\("([^"]+)"\)', re.MULTILINE)
CARD_ID = re.compile(r'^id\s*=\s*&"([^"]+)"\s*$', re.MULTILINE)
RESOURCE_PATH = re.compile(r'^\[ext_resource\s+[^\n]*?\bpath="res://([^"]+)"', re.MULTILINE)
SHADER_INCLUDE = re.compile(r'^\s*#include\s+"res://([^"]+)"', re.MULTILINE)
EXPORT_RANGE = re.compile(r"^\s*@export_range\(")
DECLARATION = re.compile(r"\bvar\s+\w+")
CHINESE_COMMENT = re.compile(r"#[^\n]*[\u3400-\u9fff]")
FOCUS_SHADER = "res://shaders/gamepad_focus_glow.gdshader"
FOCUS_API = Path("scripts/ui/focus_outline.gd")


def repository_files(project: Path) -> set[Path]:
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=project,
    )
    return {
        Path(name) for name in paths.decode().split("\0")
        if name and (project / name).is_file()
    }


def is_card_definition(source: str) -> bool:
    if CARD_HEADER.search(source.split("\n", 1)[0]):
        return True
    card_script = CARD_SCRIPT_ID.search(source)
    _, section, body = source.partition("\n[resource]\n")
    assigned_script = RESOURCE_SCRIPT.search(body) if section else None
    return bool(card_script and assigned_script and card_script[1] == assigned_script[1])


def lint(project: Path, files: set[Path]) -> list[str]:
    errors = []
    cards: dict[str, Path] = {}
    for path in sorted(files):
        suffix = path.suffix
        sidecar = None
        if suffix in UID_TYPES:
            sidecar = path.with_suffix(suffix + ".uid")
        elif suffix in IMPORT_TYPES and path.parts[0] in RUNTIME_DIRS:
            sidecar = path.with_suffix(suffix + ".import")
        if sidecar is not None and sidecar not in files:
            errors.append(f"{path}: 缺少 {sidecar.name}，请让 Godot 生成并随源文件提交")

        if suffix in {".tscn", ".tres", ".gdshader", ".gdshaderinc"}:
            source = (project / path).read_text(encoding="utf-8")
            resource_paths = RESOURCE_PATH.findall(source)
            for target in [*resource_paths, *SHADER_INCLUDE.findall(source)]:
                if Path(target) not in files:
                    errors.append(f"{path}: res://{target} 缺失或被 Git 忽略")
            if suffix == ".tres" and is_card_definition(source):
                if not path.is_relative_to(CARD_DIR):
                    errors.append(f"{path}: CardData 定义应位于 {CARD_DIR}/")
                match = CARD_ID.search(source)
                if match is None:
                    errors.append(f"{path}: CardData 定义缺少非空 id")
                elif match[1] in cards:
                    errors.append(f"{path}: CardData ID {match[1]} 与 {cards[match[1]]} 重复")
                else:
                    cards[match[1]] = path

        if suffix == ".gd" and path.parts[0] == "scripts":
            source = (project / path).read_text(encoding="utf-8")
            waiting_for_declaration = False
            for line_number, line in enumerate(source.splitlines(), 1):
                code = line.split("#", 1)[0]
                waiting_for_declaration |= bool(EXPORT_RANGE.search(code))
                if waiting_for_declaration and DECLARATION.search(code):
                    if not CHINESE_COMMENT.search(line):
                        errors.append(f"{path}:{line_number}: 调参字段需要同行中文注释")
                    waiting_for_declaration = False
                if path != FOCUS_API and FOCUS_SHADER in code:
                    errors.append(f"{path}:{line_number}: 通过 {FOCUS_API} 创建呼吸光材质")
    return errors


def main() -> int:
    files = repository_files(PROJECT)
    errors = lint(PROJECT, files)
    for error in errors:
        print(error)
    if not errors:
        print(f"项目 lint 通过（{len(files)} 个文件）")
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(main())
