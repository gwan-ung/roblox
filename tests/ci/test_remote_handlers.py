"""Remote 처리부 목록 검사 (Sprint 11, tech-debt #17, 평가 #11).

모든 Remote는 정확히 한쪽에 속해야 한다:
- 클라이언트 → 서버: 서버 코드에 처리부가 있다(`connect(Names.X, …)` 또는 `Remotes.event(Names.X).OnServerEvent`).
- 서버 → 클라이언트 전용: `Remotes.ClientBound`에 있고, SyncService가 받아서 버린다.
둘 다이거나 둘 다 아니면 실패한다(새 Remote를 추가하고 한쪽을 빠뜨리면 여기서 잡힌다).
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REMOTES = ROOT / "src" / "shared" / "Net" / "Remotes.luau"
SERVER = ROOT / "src" / "server"


def remote_entries(text: str) -> list[tuple[str, str]]:
    """Names 표의 (키, 값) 전부. 키와 값이 달라도 빠뜨리지 않는다."""
    block = re.search(r"Remotes\.Names = table\.freeze\(\{(.*?)\}\)", text, re.S)
    assert block, "Remotes.Names 표를 찾지 못했다"
    return re.findall(r"^\s*(\w+)\s*=\s*\"([^\"]*)\"", block.group(1), re.M)


def remote_names(text: str) -> set[str]:
    return {key for key, _ in remote_entries(text)}


def client_bound(text: str) -> set[str]:
    block = re.search(r"Remotes\.ClientBound = table\.freeze\(\{(.*?)\}\)", text, re.S)
    assert block, "Remotes.ClientBound 표를 찾지 못했다"
    return set(re.findall(r"Remotes\.Names\.(\w+)", block.group(1)))


def server_handlers() -> set[str]:
    handled: set[str] = set()
    for path in SERVER.rglob("*.luau"):
        if path.name.endswith(".spec.luau"):
            continue
        source = path.read_text(encoding="utf-8")
        handled.update(re.findall(r"\bconnect\(Names\.(\w+)", source))
        handled.update(re.findall(r"Remotes\.event\((?:Remotes\.)?Names\.(\w+)\)\.OnServerEvent", source))
    return handled


class RemoteHandlerTest(unittest.TestCase):
    def setUp(self):
        text = REMOTES.read_text(encoding="utf-8")
        self.names = remote_names(text)
        self.client_bound = client_bound(text)
        self.handled = server_handlers()

    def test_names_found(self):
        self.assertGreaterEqual(len(self.names), 9)

    def test_name_keys_match_values(self):
        # Remotes.event는 이름 값으로 RemoteEvent를 찾는다. 키와 값이 다르면 처리부 검사가 엇나간다
        text = REMOTES.read_text(encoding="utf-8")
        for key, value in remote_entries(text):
            with self.subTest(remote=key):
                self.assertEqual(key, value)

    def test_sync_service_drops_client_bound(self):
        source = (SERVER / "Services" / "SyncService.luau").read_text(encoding="utf-8")
        self.assertRegex(
            source,
            r"for _, name in Remotes\.ClientBound do\s+Remotes\.event\(name\)\.OnServerEvent:Connect\(function\(\) end\)",
        )

    def test_every_remote_has_exactly_one_side(self):
        for name in sorted(self.names):
            with self.subTest(remote=name):
                handled = name in self.handled
                bound = name in self.client_bound
                self.assertTrue(handled or bound, f"{name}: 서버 처리부도 ClientBound도 아니다")
                self.assertFalse(handled and bound, f"{name}: 서버 처리부와 ClientBound 둘 다다")

    def test_client_bound_names_exist(self):
        self.assertLessEqual(self.client_bound, self.names)


if __name__ == "__main__":
    unittest.main()
