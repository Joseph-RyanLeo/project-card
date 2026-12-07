from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from tools.lint_project import lint
from tools.run_godot import run_godot


class ProjectLintTest(unittest.TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.files = set()

    def add_file(self, name: str, content: str = "") -> None:
        relative = Path(name)
        path = self.root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
        self.files.add(relative)

    def test_valid_nested_card_and_multiline_parameter(self):
        self.add_file("scripts/card.gd", "@export_range(0, 8)\nvar spacing := 3 # 控制间距\n")
        self.add_file("scripts/card.gd.uid", "uid://card\n")
        self.add_file(
            "resources/cards/nested/unit.tres",
            '[gd_resource type="Resource" script_class="CardData" format=3]\n'
            '[ext_resource type="Script" path="res://scripts/card.gd" id="1"]\n'
            '[resource]\nid = &"unit"\n',
        )
        self.assertEqual(lint(self.root, self.files), [])

    def test_invalid_files_report_actionable_errors(self):
        self.add_file(
            "scripts/other.gd",
            'const GLOW = preload("res://shaders/gamepad_focus_glow.gdshader")\n'
            '@export_range(0, 8) var spacing := 3 # Labels\n',
        )
        card = '[gd_resource type="Resource" script_class="CardData"]\n[resource]\nid = &"unit"\n'
        self.add_file("resources/cards/unit.tres", card)
        self.add_file("resources/unlisted.tres", card)
        self.add_file(
            "resources/hidden_card.tres",
            '[gd_resource type="Resource" format=3]\n'
            '[ext_resource type="Script" path="res://scripts/data/card_data.gd" id="1"]\n'
            '[resource]\nscript = ExtResource("1")\nid = &"hidden"\n',
        )
        self.add_file("scripts/data/card_data.gd")
        self.add_file("scripts/data/card_data.gd.uid", "uid://card_data\n")
        self.add_file("scripts/level.tscn", '[ext_resource type="Texture2D" path="res://ignored.png" id="1"]\n')
        self.add_file("assets/a.png")
        errors = "\n".join(lint(self.root, self.files))
        for fragment in ("other.gd.uid", "同行中文注释", "focus_outline.gd", "CardData ID unit",
                         "CardData 定义应位于", "hidden_card.tres", "res://ignored.png", "a.png.import"):
            self.assertIn(fragment, errors)


class GodotRunnerTest(unittest.TestCase):
    def test_rejects_overrides_before_launch(self):
        for arg in ("--path", "--path=elsewhere", "--log-file", "--log-file=elsewhere"):
            with self.subTest(arg=arg):
                with self.assertRaises(ValueError):
                    run_godot("engine", [arg], "test")


if __name__ == "__main__":
    unittest.main()
