"""Luau 타입 검사 — rojo sourcemap을 만들고 luau-lsp analyze로 src 전체를 검사한다.

    python3 scripts/luau/typecheck.py

Roblox 타입 정의 파일은 luau-lsp 저장소의 고정 커밋에서 받아 build/types에 캐시하고,
SHA-256이 다르면 쓰지 않는다. 오류가 있으면 종료 코드 1.
"""

from __future__ import annotations

import contextlib
import hashlib
import os
import re
import stat
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.request
from collections.abc import Iterator
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))

from scripts.utf8_stdio import use_utf8  # noqa: E402

# luau-lsp 1.70.1 태그의 커밋. rokit.toml의 luau-lsp 버전을 올리면 함께 갱신한다.
DEFINITIONS_COMMIT = "0382dc76ca9b73df3c8e7c9cd85a8dd493cbd0ae"
DEFINITIONS_URL = (
    f"https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/{DEFINITIONS_COMMIT}/scripts/globalTypes.d.luau"
)
DEFINITIONS_SHA256 = "2857efa8245485f8c25c19c018ee1ef9b46afab4efd2ea70fc3257cd3faf7080"
DEFINITIONS_PATH = ROOT / "build" / "types" / f"globalTypes.{DEFINITIONS_COMMIT[:12]}.d.luau"
SOURCEMAP = "sourcemap.json"  # 저장소 루트 기준 (.gitignore에 있음)


def sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def ensure_definitions() -> Path:
    if DEFINITIONS_PATH.exists() and sha256(DEFINITIONS_PATH.read_bytes()) == DEFINITIONS_SHA256:
        return DEFINITIONS_PATH
    with urllib.request.urlopen(DEFINITIONS_URL, timeout=60) as response:
        data = response.read()
    actual = sha256(data)
    if actual != DEFINITIONS_SHA256:
        raise RuntimeError(f"타입 정의 파일 해시 불일치: 기대 {DEFINITIONS_SHA256}, 실제 {actual}")
    DEFINITIONS_PATH.parent.mkdir(parents=True, exist_ok=True)
    DEFINITIONS_PATH.write_bytes(data)
    return DEFINITIONS_PATH


def require_tool(name: str) -> str:
    path = shutil.which(name)
    if path is None:
        raise RuntimeError(f"{name}을 찾을 수 없다.\n  FIX: rokit install (버전은 rokit.toml)")
    return path


JUNCTION_PREFIX = "luau-typecheck-"
STALE_JUNCTION_SECONDS = 3600


def is_junction(path: Path) -> bool:
    try:
        attributes = getattr(os.lstat(path), "st_file_attributes", 0)
    except OSError:
        return False
    return bool(attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT)


def remove_stale_junctions() -> None:
    """강제 종료로 남은 junction을 지운다. junction 자체만 지우고, 그 안으로 재귀하지 않는다."""
    now = time.time()
    for holder in Path(tempfile.gettempdir()).glob(f"{JUNCTION_PREFIX}*"):
        try:
            if now - holder.stat().st_mtime < STALE_JUNCTION_SECONDS:
                continue  # 다른 실행이 쓰고 있을 수 있다
            link = holder / "repo"
            if is_junction(link):
                os.rmdir(link)
            holder.rmdir()
        except OSError:
            continue


@contextlib.contextmanager
def ascii_workdir() -> Iterator[Path]:
    """luau-lsp는 Windows에서 ASCII가 아닌 경로(예: 바탕 화면)를 열지 못한다.
    그런 경우 임시 폴더에 저장소를 가리키는 junction을 만들어 그 경로에서 실행한다."""
    if os.name != "nt" or str(ROOT).isascii():
        yield ROOT
        return
    remove_stale_junctions()
    holder = Path(tempfile.mkdtemp(prefix=JUNCTION_PREFIX))
    link = holder / "repo"
    created = subprocess.run(["cmd", "/c", "mklink", "/J", str(link), str(ROOT)], capture_output=True)
    if created.returncode != 0 or not str(link).isascii():
        holder.rmdir()
        raise RuntimeError("ASCII 경로 junction을 만들지 못했다. 저장소를 ASCII 경로로 옮겨 실행하라.")
    try:
        yield link
    finally:
        os.rmdir(link)  # junction만 지운다. 대상 폴더는 건드리지 않는다.
        holder.rmdir()


def relativize(output: str, workdir: Path) -> str:
    """실행 경로 접두어(임시 junction 포함)를 지워 저장소 기준 경로로 보여준다."""
    separator = r"[\\/]"
    prefix = separator.join(re.escape(part) for part in re.split(separator, str(workdir)))
    return re.sub(prefix + separator, "", output, flags=re.IGNORECASE)


def main() -> int:
    try:
        rojo = require_tool("rojo")
        luau_lsp = require_tool("luau-lsp")
        definitions = ensure_definitions().relative_to(ROOT).as_posix()
    except (RuntimeError, OSError) as error:
        print(f"typecheck: {error}")
        if isinstance(error, OSError):
            print(
                "  FIX: 타입 정의 파일을 받으려면 네트워크가 필요하다. 연결을 확인하거나, "
                f"다른 PC에서 받은 {DEFINITIONS_PATH.relative_to(ROOT).as_posix()}를 같은 경로에 둔다."
            )
        return 1

    try:
        with ascii_workdir() as workdir:
            sourcemap = subprocess.run(
                [rojo, "sourcemap", "default.project.json", "--output", SOURCEMAP],
                cwd=workdir,
            )
            if sourcemap.returncode != 0:
                print("typecheck: rojo sourcemap 실패")
                return 1
            analyze = subprocess.run(
                [
                    luau_lsp,
                    "analyze",
                    "--platform=roblox",
                    f"--sourcemap={SOURCEMAP}",
                    f"--definitions=@roblox={definitions}",
                    "src",
                ],
                cwd=workdir,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            )
            output = relativize(analyze.stdout + analyze.stderr, workdir)
    except (RuntimeError, OSError) as error:
        print(f"typecheck: {error}")
        return 1
    if output.strip():
        print(output.rstrip())
    print(f"typecheck: {'통과' if analyze.returncode == 0 else '실패'}")
    return 0 if analyze.returncode == 0 else 1


if __name__ == "__main__":
    use_utf8()
    sys.exit(main())
