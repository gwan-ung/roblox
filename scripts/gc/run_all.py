"""엔트로피 점검(GC) — 보고 전용. 파일을 고치거나 지우지 않는다.

    python3 scripts/gc/run_all.py

ERROR가 하나라도 있으면 종료 코드 1. WARN은 보고만 한다.
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from scripts.arch import luau_imports as arch  # noqa: E402
from scripts.utf8_stdio import use_utf8  # noqa: E402

ROOT = arch.REPO_ROOT
PATH_PREFIXES = ("src/", "docs/", "scripts/", "tests/", ".github/")
ROOT_FILES = re.compile(r"^[\w.-]+\.(md|json|toml|yml)$|^Makefile$")
AGENTS_MAX_LINES = 150
FILE_WARN_LINES, FILE_ERROR_LINES = 300, 500
STALE_DAYS = 30


def doc_files() -> list[Path]:
    return sorted([*ROOT.glob("*.md"), *(ROOT / "docs").rglob("*.md")])


def check_architecture() -> tuple[list[str], list[str]]:
    violations = arch.scan_all(ROOT)
    new, stale = arch.diff_baseline(violations, arch.load_baseline(ROOT))
    errors = [v.format() for v in new]
    errors += [
        f"{e['file']} imports {e['imports']} — 이미 고친 위반이 기준선에 남아 있다. "
        "FIX: python3 scripts/arch/check.py --prune"
        for e in stale
    ]
    return errors, []


def check_layer_docs() -> tuple[list[str], list[str]]:
    config = arch.load_config(ROOT)
    layers_md = (ROOT / arch.DOC).read_text(encoding="utf-8")
    errors = [
        f"{arch.DOC} — 레이어 `{name}` 설명이 없다. FIX: 계층 표에 행을 추가하라."
        for name in config["layers"]
        if f"`{name}`" not in layers_md
    ]
    documented = set(re.findall(r"^\| `((?:shared|server|client)/\w+)` \|", layers_md, re.M))
    errors += [
        f"{arch.DOC} — `{name}`은 layers.json에 없는 레이어다. FIX: 표에서 지우거나 layers.json에 추가하라(사람 승인)."
        for name in sorted(documented - set(config["layers"]))
    ]
    return errors, []


def check_doc_paths() -> tuple[list[str], list[str]]:
    errors: list[str] = []
    for doc in doc_files():
        rel = doc.relative_to(ROOT).as_posix()
        in_fence = False
        for number, line in enumerate(doc.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith(("```", "~~~")):
                in_fence = not in_fence
                continue
            if in_fence:
                continue
            candidates = [(c, ROOT) for c in re.findall(r"`([^`\s]+)`", line)]
            candidates += [
                (c.split("#")[0], doc.parent)
                for c in re.findall(r"\]\(([^)\s]+)\)", line)
                if not c.startswith(("http://", "https://", "#", "mailto:"))
            ]
            for candidate, base in candidates:
                if any(ch in candidate for ch in "<>{}*|"):
                    continue
                if base is ROOT and not (
                    candidate.startswith(PATH_PREFIXES) or ROOT_FILES.match(candidate)
                ):
                    continue
                if not candidate or (base / candidate).exists():
                    continue
                errors.append(
                    f"{rel}:{number} — 없는 경로를 가리킨다: {candidate}. "
                    "FIX: 경로를 고치거나 문장을 지워라."
                )
    return errors, []


def check_agents_size() -> tuple[list[str], list[str]]:
    count = len((ROOT / "AGENTS.md").read_text(encoding="utf-8").splitlines())
    if count > AGENTS_MAX_LINES:
        return [
            f"AGENTS.md — {count}줄 (한도 {AGENTS_MAX_LINES}). FIX: 상세 내용을 docs/로 옮기고 링크만 남겨라."
        ], []
    return [], []


def check_file_sizes() -> tuple[list[str], list[str]]:
    errors, warnings = [], []
    for file in arch.source_files(ROOT, arch.load_config(ROOT)):
        count = len(file.read_text(encoding="utf-8").splitlines())
        rel = file.relative_to(ROOT).as_posix()
        if count > FILE_ERROR_LINES:
            errors.append(f"{rel} — {count}줄 (한도 {FILE_ERROR_LINES}). FIX: 책임별로 모듈을 나눠라.")
        elif count > FILE_WARN_LINES:
            warnings.append(f"{rel} — {count}줄 (권장 {FILE_WARN_LINES} 이하).")
    return errors, warnings


def check_quality_score() -> tuple[list[str], list[str]]:
    config = arch.load_config(ROOT)
    text = (ROOT / "docs/QUALITY_SCORE.md").read_text(encoding="utf-8")
    rows = dict(re.findall(r"^\| `([\w/]+)` \| (있음|없음) \|", text, re.M))
    src = ROOT / config["source_root"]
    warnings = []
    for name in config["layers"]:
        has_code = any((src / name).rglob("*.luau")) or any((src / name).rglob("*.lua"))
        recorded = rows.get(name)
        if recorded is None:
            warnings.append(f"docs/QUALITY_SCORE.md — `{name}` 행이 없다.")
        elif (recorded == "있음") != has_code:
            actual = "있음" if has_code else "없음"
            warnings.append(f"docs/QUALITY_SCORE.md — `{name}` 코드 열이 실제({actual})와 다르다.")
    return [], warnings


def _last_commit_time(path: str) -> int | None:
    try:
        out = subprocess.run(
            ["git", "log", "-1", "--format=%ct", "--", path],
            cwd=ROOT,
            capture_output=True,
            text=True,
            check=True,
        ).stdout.strip()
    except (OSError, subprocess.CalledProcessError):
        return None
    return int(out) if out else None


def check_doc_freshness() -> tuple[list[str], list[str]]:
    src_time = _last_commit_time("src")
    if src_time is None:
        return [], ["git 이력이 없어 문서 최신성 점검을 건너뛰었다."]
    warnings = []
    for doc in ("ARCHITECTURE.md", arch.DOC, "docs/QUALITY_SCORE.md"):
        doc_time = _last_commit_time(doc)
        if doc_time is not None and (src_time - doc_time) > STALE_DAYS * 86400:
            days = (src_time - doc_time) // 86400
            warnings.append(f"{doc} — src/보다 {days}일 오래됐다. 내용이 아직 맞는지 확인하라.")
    return [], warnings


CHECKS = [
    ("architecture", check_architecture),
    ("layer-docs", check_layer_docs),
    ("doc-paths", check_doc_paths),
    ("agents-size", check_agents_size),
    ("file-size", check_file_sizes),
    ("quality-score", check_quality_score),
    ("doc-freshness", check_doc_freshness),
]


def main() -> int:
    total_errors = 0
    for name, check in CHECKS:
        errors, warnings = check()
        total_errors += len(errors)
        status = "FAIL" if errors else ("WARN" if warnings else "OK")
        print(f"[{status}] {name}")
        for message in errors:
            print(f"  ERROR: {message}")
        for message in warnings:
            print(f"  WARN: {message}")
    print(f"gc: ERROR {total_errors}건")
    return 1 if total_errors else 0


if __name__ == "__main__":
    use_utf8()
    sys.exit(main())
