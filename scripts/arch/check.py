"""레이어 경계 검사 CLI.

    python3 scripts/arch/check.py           위반을 출력하고, 새 위반이 있으면 종료 코드 1
    python3 scripts/arch/check.py --prune   이미 고친 항목을 known-violations.json에서 제거

기준선(known-violations.json)에 항목을 추가하는 기능은 일부러 없다 — 래칫은 줄어들기만 한다.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from scripts.arch import luau_imports as arch  # noqa: E402
from scripts.utf8_stdio import use_utf8  # noqa: E402


def main(argv: list[str]) -> int:
    root = arch.REPO_ROOT
    violations = arch.scan_all(root)
    baseline = arch.load_baseline(root)
    new, stale = arch.diff_baseline(violations, baseline)

    if "--prune" in argv:
        kept = [entry for entry in baseline if entry not in stale]
        (root / arch.BASELINE_REL).write_text(
            json.dumps(kept, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        print(f"기준선에서 {len(stale)}건 제거, {len(kept)}건 남음.")
        stale = []

    for violation in new:
        print(violation.format())
    for entry in stale:
        print(
            f"STALE: {entry['file']} imports {entry['imports']} — 이미 해결됐다. "
            "FIX: python3 scripts/arch/check.py --prune 으로 기준선에서 제거하라."
        )
    print(
        f"architecture: 파일 위반 {len(violations)}건 "
        f"(기준선 {len(baseline)}건, 새 위반 {len(new)}건, 정리 필요 {len(stale)}건)"
    )
    return 1 if new or stale else 0


if __name__ == "__main__":
    use_utf8()
    sys.exit(main(sys.argv[1:]))
