"""Luau require 스캐너 — 레이어 경계를 기계적으로 검사한다.

경계 테스트(tests/architecture)와 GC(scripts/gc)가 함께 쓴다. 표준 라이브러리만 사용.
규칙의 원본은 tests/architecture/layers.json, 설명은 docs/architecture/LAYERS.md.
"""

from __future__ import annotations

import json
import re
from dataclasses import asdict, dataclass
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
CONFIG_REL = Path("tests/architecture/layers.json")
BASELINE_REL = Path("tests/architecture/known-violations.json")
DOC = "docs/architecture/LAYERS.md"

_LONG_OPEN = re.compile(r"\[(=*)\[")
_REQUIRE_TOKEN = re.compile(r"(?<![\w.:])require\b")
_REQUIRE_CALL = re.compile(r"require\s*(?:::\s*[\w.]+\s*\)\s*)?\(")
_CHAIN = re.compile(r"^[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*$")
_LOCAL = re.compile(r"^[ \t]*local\s+([A-Za-z_]\w*)\s*(?::[^=\n]+)?=[ \t]*(.+?)[ \t]*;?[ \t]*$", re.M)
_STRING = re.compile(r"""^(["'])(.+)\1$""")


@dataclass(frozen=True)
class Violation:
    kind: str  # layer | unresolved | unlayered-file | unlayered-target | api
    file: str
    line: int
    imports: str
    from_layer: str
    to_layer: str
    fix: str

    @property
    def key(self) -> tuple[str, str]:
        return (self.file, self.imports)

    def format(self) -> str:
        if self.kind == "layer":
            head = f"{self.from_layer} cannot import {self.to_layer}"
        elif self.kind == "unresolved":
            head = "require 대상을 정적으로 해석할 수 없다"
        elif self.kind == "unlayered-file":
            head = "파일이 어떤 레이어에도 속하지 않는다"
        elif self.kind == "unlayered-target":
            head = "require 대상이 레이어 밖에 있다"
        else:
            head = f"{self.from_layer} 에서 사용할 수 없는 API"
        return (
            f"VIOLATION: {self.file}:{self.line} imports {self.imports} — {head}. See {DOC}\n"
            f"  FIX: {self.fix}"
        )

    def to_baseline(self) -> dict:
        data = asdict(self)
        data.pop("fix")
        data["reason"] = ""
        return data


def load_config(root: Path = REPO_ROOT) -> dict:
    return json.loads((root / CONFIG_REL).read_text(encoding="utf-8"))


def load_baseline(root: Path = REPO_ROOT) -> list[dict]:
    path = root / BASELINE_REL
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else []


def strip_source(src: str) -> tuple[str, str]:
    """(주석 제거본, 주석+문자열 내용 제거본)을 같은 길이로 돌려준다."""
    code: list[str] = []
    masked: list[str] = []
    i, n = 0, len(src)

    def blank(text: str) -> str:
        return re.sub(r"[^\n]", " ", text)

    while i < n:
        c = src[i]
        if src.startswith("--", i):
            m = _LONG_OPEN.match(src, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                j = src.find(close, m.end())
                end = n if j < 0 else j + len(close)
            else:
                j = src.find("\n", i)
                end = n if j < 0 else j
            code.append(blank(src[i:end]))
            masked.append(blank(src[i:end]))
            i = end
            continue
        if c in "\"'`":
            j = i + 1
            while j < n and src[j] != c and src[j] != "\n":
                if src[j] == "\\":
                    j += 1
                j += 1
            end = min(j + 1, n)
            code.append(src[i:end])
            masked.append(blank(src[i:end]))
            i = end
            continue
        m = _LONG_OPEN.match(src, i)
        if m:
            close = "]" + m.group(1) + "]"
            j = src.find(close, m.end())
            end = n if j < 0 else j + len(close)
            code.append(src[i:end])
            masked.append(blank(src[i:end]))
            i = end
            continue
        code.append(c)
        masked.append(c)
        i += 1
    return "".join(code), "".join(masked)


def normalize(expr: str) -> str:
    e = re.sub(r"\s+", "", expr)
    while e.startswith("(") and e.endswith(")"):
        e = e[1:-1]
    e = re.sub(r"::[\w.]+$", "", e)
    e = re.sub(r"""game:GetService\((["'])(\w+)\1\)""", r"\2", e)
    e = re.sub(r""":(?:WaitForChild|FindFirstChild)\((["'])(\w+)\1(?:,[^)]*)?\)""", r".\2", e)
    e = re.sub(r"""\[(["'])(\w+)\1\]""", r".\2", e)
    e = re.sub(r"^game\.", "", e)
    return e


def find_requires(code: str, masked: str) -> list[tuple[int, str | None]]:
    """(줄 번호, 인자 식) 목록. 호출 형태가 아닌 require 토큰은 인자가 None."""
    found: list[tuple[int, str | None]] = []
    for token in _REQUIRE_TOKEN.finditer(masked):
        line = masked.count("\n", 0, token.start()) + 1
        call = _REQUIRE_CALL.match(masked, token.start())
        if not call:
            found.append((line, None))
            continue
        depth, j = 1, call.end()
        while j < len(masked) and depth:
            if masked[j] == "(":
                depth += 1
            elif masked[j] == ")":
                depth -= 1
            j += 1
        found.append((line, code[call.end() : j - 1]))
    return found


def collect_aliases(code: str) -> dict[str, list[str]]:
    aliases: dict[str, list[str]] = {}
    for m in _LOCAL.finditer(code):
        name, value = m.group(1), normalize(m.group(2))
        if _CHAIN.match(value) and value != name and name not in aliases:
            aliases[name] = value.split(".")
    return aliases


def instance_path(rel: Path) -> tuple[list[str], bool]:
    """src 기준 상대 경로 -> (Roblox 인스턴스 경로, init 파일 여부)."""
    parts = list(rel.parts)
    stem = parts[-1]
    for suffix in (".luau", ".lua"):
        if stem.endswith(suffix):
            stem = stem[: -len(suffix)]
    for suffix in (".server", ".client"):
        if stem.endswith(suffix):
            stem = stem[: -len(suffix)]
    if stem == "init":
        return parts[:-1], True
    return parts[:-1] + [stem], False


def resolve(expr: str, rel: Path, aliases: dict[str, list[str]], config: dict):
    """require 인자를 해석한다. 반환: ("src", [경로]) | ("external", None) | ("unresolved", None)."""
    path, _ = instance_path(rel)
    e = normalize(expr)

    string = _STRING.match(e)
    if string:
        spec = string.group(2)
        if spec.startswith("@") and not spec.startswith("@self"):
            return "unresolved", None
        # "./"는 스크립트의 부모 기준(init이면 폴더의 부모), "@self"는 스크립트 자신 기준.
        base = list(path) if spec.startswith("@self") else path[:-1]
        for part in spec.split("/"):
            if part in (".", "@self", ""):
                continue
            if part == "..":
                if not base:
                    return "unresolved", None
                base.pop()
            else:
                base.append(part)
        return "src", base

    if not _CHAIN.match(e):
        return "unresolved", None
    segs = e.split(".")
    for _ in range(10):
        if segs[0] in aliases:
            segs = aliases[segs[0]] + segs[1:]
        else:
            break

    if segs[0] == "script":
        cur = list(path)
        for seg in segs[1:]:
            if seg == "Parent":
                if len(cur) <= 1:
                    return "unresolved", None
                cur.pop()
            else:
                cur.append(seg)
        return "src", cur

    joined = ".".join(segs)
    for prefix in config.get("external_prefixes", []):
        if joined == prefix or joined.startswith(prefix + "."):
            return "external", None
    for prefix, root in sorted(config["mounts"].items(), key=lambda kv: -len(kv[0])):
        if joined == prefix or joined.startswith(prefix + "."):
            rest = joined[len(prefix) :].strip(".")
            return "src", [root] + ([s for s in rest.split(".")] if rest else [])
    return "unresolved", None


def layer_of(path: list[str], layers: dict) -> str | None:
    if len(path) >= 2:
        name = f"{path[0]}/{path[1]}"
        if name in layers:
            return name
    return None


def _layer_fix(src: str, dst: str, layers: dict) -> str:
    allowed = ", ".join(layers[src]) or "(없음)"
    src_root, dst_root = src.split("/")[0], dst.split("/")[0]
    if {src_root, dst_root} == {"client", "server"}:
        hint = (
            "클라이언트와 서버는 서로 require할 수 없다. src/shared/Net에 Remote를 정의하고 "
            "RemoteEvent/RemoteFunction으로 통신하라 (docs/golden-principles/NETWORKING.md)."
        )
    elif src_root == "shared":
        hint = (
            "shared는 서버와 클라이언트 양쪽에 복제된다. 이 코드를 server/client로 옮기거나 "
            "필요한 값을 호출하는 쪽에서 인자로 넘겨라."
        )
    else:
        hint = (
            "의존성은 아래 방향으로만 흐른다. 공통 로직을 허용된 하위 레이어로 내리거나 "
            "상위 레이어가 콜백/인자로 주입하라."
        )
    return f"{hint} {src}가 require할 수 있는 레이어: {allowed}"


def scan_file(file: Path, root: Path, config: dict) -> list[Violation]:
    layers = config["layers"]
    src_root = root / config["source_root"]
    rel = file.relative_to(src_root)
    display = file.relative_to(root).as_posix()
    path, _ = instance_path(rel)
    from_layer = layer_of(path, layers)
    if from_layer is None:
        return [
            Violation(
                "unlayered-file",
                display,
                1,
                "-",
                "-",
                "-",
                "파일을 레이어 폴더(" + ", ".join(f"src/{name}" for name in layers) + ") 중 하나로 옮겨라.",
            )
        ]

    code, masked = strip_source(file.read_text(encoding="utf-8"))
    aliases = collect_aliases(code)
    dynamic_ok = display in config.get("dynamic_require_allowlist", [])
    out: list[Violation] = []

    for line, expr in find_requires(code, masked):
        if expr is None:
            if not dynamic_ok:
                out.append(
                    Violation(
                        "unresolved",
                        display,
                        line,
                        "require(별칭)",
                        from_layer,
                        "-",
                        "require를 변수에 담거나 인자로 넘기지 말고 require(<경로>) 형태로 직접 호출하라.",
                    )
                )
            continue
        shown = normalize(expr)
        status, target = resolve(expr, rel, aliases, config)
        if status == "external":
            continue
        if status == "unresolved":
            if not dynamic_ok:
                out.append(
                    Violation(
                        "unresolved",
                        display,
                        line,
                        shown,
                        from_layer,
                        "-",
                        "정적 경로로 require하라: require(ReplicatedStorage.Shared.<Layer>.<Module>), "
                        "require(ServerScriptService.Server.<Layer>.<Module>) 또는 script 기준 상대 경로 "
                        "(docs/golden-principles/IMPORTS.md).",
                    )
                )
            continue
        to_layer = layer_of(target, layers)
        if to_layer is None:
            out.append(
                Violation(
                    "unlayered-target",
                    display,
                    line,
                    shown,
                    from_layer,
                    "/".join(target) or "-",
                    "대상 모듈을 레이어 폴더 안으로 옮기거나 tests/architecture/layers.json과 "
                    f"{DOC}에 레이어를 추가하라(사람 승인 필요).",
                )
            )
        elif to_layer != from_layer and to_layer not in layers[from_layer]:
            out.append(
                Violation(
                    "layer",
                    display,
                    line,
                    shown,
                    from_layer,
                    to_layer,
                    _layer_fix(from_layer, to_layer, layers),
                )
            )

    for rule in config.get("restricted_apis", []):
        if from_layer in rule["allowed_layers"]:
            continue
        for m in re.finditer(rule["pattern"], code):
            out.append(
                Violation(
                    "api",
                    display,
                    code.count("\n", 0, m.start()) + 1,
                    m.group(0),
                    from_layer,
                    ", ".join(rule["allowed_layers"]),
                    rule["fix"],
                )
            )
            break
    return out


def source_files(root: Path, config: dict) -> list[Path]:
    src_root = root / config["source_root"]
    return sorted(p for ext in ("*.luau", "*.lua") for p in src_root.rglob(ext))


def scan_all(root: Path = REPO_ROOT, config: dict | None = None) -> list[Violation]:
    config = config or load_config(root)
    out: list[Violation] = []
    for file in source_files(root, config):
        out.extend(scan_file(file, root, config))
    return out


def diff_baseline(violations: list[Violation], baseline: list[dict]):
    """(기준선에 없는 새 위반, 이미 고쳐졌는데 기준선에 남은 항목)."""
    known = {(entry["file"], entry["imports"]) for entry in baseline}
    current = {v.key for v in violations}
    new = [v for v in violations if v.key not in known]
    stale = [entry for entry in baseline if (entry["file"], entry["imports"]) not in current]
    return new, stale
