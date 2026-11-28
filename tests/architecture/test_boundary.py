"""레이어 경계 테스트 — 실제 src/를 검사한다.

실행: python3 -m unittest discover -s tests -t . -p "test_*.py"
규칙: tests/architecture/layers.json / 설명: docs/architecture/LAYERS.md
"""

import unittest

from scripts.arch import luau_imports as arch


class BoundaryTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.config = arch.load_config()
        cls.violations = arch.scan_all(config=cls.config)
        cls.baseline = arch.load_baseline()
        cls.new, cls.stale = arch.diff_baseline(cls.violations, cls.baseline)

    def test_no_new_violations(self):
        message = "\n".join(v.format() for v in self.new)
        self.assertFalse(self.new, f"새 아키텍처 위반:\n{message}")

    def test_ratchet_only_shrinks(self):
        self.assertFalse(
            self.stale,
            "이미 고친 위반이 known-violations.json에 남아 있다. "
            "FIX: python3 scripts/arch/check.py --prune\n"
            + "\n".join(f"{e['file']} imports {e['imports']}" for e in self.stale),
        )
        self.assertLessEqual(len(self.violations), len(self.baseline))

    def test_layer_folders_match_config(self):
        src = arch.REPO_ROOT / self.config["source_root"]
        declared = set(self.config["layers"])
        on_disk = {
            f"{root.name}/{layer.name}"
            for root in src.iterdir()
            if root.is_dir()
            for layer in root.iterdir()
            if layer.is_dir()
        }
        self.assertEqual(
            declared,
            on_disk,
            "src/의 폴더와 layers.json의 레이어가 다르다. "
            "FIX: 레이어를 추가/삭제하려면 layers.json과 docs/architecture/LAYERS.md를 함께 고쳐라.",
        )

    def test_layer_rules_reference_known_layers(self):
        layers = self.config["layers"]
        for name, allowed in layers.items():
            for target in allowed:
                self.assertIn(target, layers, f"{name}의 허용 목록에 없는 레이어: {target}")


if __name__ == "__main__":
    unittest.main()
