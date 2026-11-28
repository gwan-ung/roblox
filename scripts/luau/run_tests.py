"""Luau 로직 테스트 러너 — src 아래의 *.spec.luau를 Lune으로 하나씩 실행한다.

    python3 scripts/luau/run_tests.py            # src 전체
    python3 scripts/luau/run_tests.py <경로 ...>  # 특정 파일이나 폴더만

spec 파일은 assert로 검증하고, 오류 없이 끝나면 통과다. Lune에는 game과 script가 없어서
Roblox API를 쓰지 않는 순수 모듈만 테스트할 수 있다 (docs/guides/testing.md).
spec이 0개이거나 하나라도 실패하면 종료 코드 1.
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from scripts.utf8_stdio import use_utf8  # noqa: E402

SOURCE = ROOT / "src"
PATTERN = "*.spec.luau"
TIMEOUT_SECONDS = 30
ROBLOX_INDEX = re.compile(
    r"attempt to index nil with '(GetService|Parent|FindFirstChild|WaitForChild|Players|Workspace|ReplicatedStorage)'"
)
PURE_HINT = (
    "Lune에는 game과 script가 없다. 테스트 대상은 Roblox API와 script 기반 require를 쓰지 않는 "
    "순수 모듈이어야 한다 (docs/guides/testing.md)."
)


def discover(paths: list[str]) -> tuple[list[Path], list[str]]:
    """(실행할 spec 절대 경로 목록, 잘못된 인자 메시지 목록). 중복은 한 번만 센다."""
    if not paths:
        return sorted(SOURCE.rglob(PATTERN)), []
    found: list[Path] = []
    invalid: list[str] = []
    for raw in paths:
        path = Path(raw).resolve()
        if path.is_dir():
            candidates = sorted(path.rglob(PATTERN))
        elif not path.exists():
            invalid.append(f"{raw}: 경로가 없다")
            continue
        elif not path.match(PATTERN):
            invalid.append(f"{raw}: spec 파일이 아니다 (이름이 {PATTERN} 형식이어야 한다)")
            continue
        else:
            candidates = [path]
        found.extend(c for c in candidates if c not in found)
    return found, invalid


def display(path: Path) -> str:
    try:
        return path.resolve().relative_to(ROOT).as_posix()
    except ValueError:
        return path.as_posix()


def run_one(lune: str, spec: Path) -> tuple[bool, str]:
    try:
        result = subprocess.run(
            [lune, "run", str(spec)],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=TIMEOUT_SECONDS,
        )
    except subprocess.TimeoutExpired:
        return False, f"시간 초과 ({TIMEOUT_SECONDS}초)"
    output = "\n".join(part for part in (result.stdout.strip(), result.stderr.strip()) if part)
    # Lune에서 game/script는 nil이라, 그 값을 인덱싱하면 "attempt to index nil with '<이름>'"이 난다.
    # 일반 nil 인덱스 버그에 잘못된 안내가 붙지 않게 game/script에서 흔히 쓰는 이름일 때만 안내한다.
    if result.returncode != 0 and ROBLOX_INDEX.search(output):
        output += f"\nHINT: {PURE_HINT}"
    return result.returncode == 0, output


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("paths", nargs="*", help="spec 파일이나 폴더 (기본: src)")
    args = parser.parse_args(argv)

    lune = shutil.which("lune")
    if lune is None:
        print("luau-test: lune을 찾을 수 없다.\n  FIX: rokit install (버전은 rokit.toml)")
        return 1

    specs, invalid = discover(args.paths)
    if invalid:
        for message in invalid:
            print(f"luau-test: {message}")
        print("  FIX: spec 파일(*.spec.luau)이나 그것을 담은 폴더를 넘겨라.")
        return 1
    if not specs:
        print(
            "luau-test: 테스트 0개 — 실행할 spec이 없으면 실패로 처리한다.\n"
            "  FIX: 테스트할 모듈 옆에 <모듈 이름>.spec.luau를 추가하라."
        )
        return 1

    failed = 0
    for spec in specs:
        ok, output = run_one(lune, spec)
        print(f"[{'PASS' if ok else 'FAIL'}] {display(spec)}")
        if not ok:
            failed += 1
            for line in (output or "(출력 없음)").splitlines():
                print(f"    {line}")
    print(f"luau-test: {len(specs)}개 중 통과 {len(specs) - failed}, 실패 {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    use_utf8()
    sys.exit(main())
