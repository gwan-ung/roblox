"""게시 워크플로 정적 검사 (Sprint 11 D-S11-6·7, TC7).

워크플로는 GitHub Actions에서만 실행되므로, 저장소 안에서 확인할 수 있는 약속을 고정한다:
- publish.yml은 수동 실행(workflow_dispatch)으로만 돈다. 푸시마다 게시하지 않는다.
- 게시 전에 ci.yml(같은 검사)을 workflow_call로 재사용하고, 게시 작업은 그 뒤에 돈다.
- Secrets 3개를 쓰고, 빠진 이름을 알리고 실패하는 단계가 있다.
- API 키를 출력하지 않는다.
YAML 라이브러리 없이 들여쓰기로 최상위 블록을 읽는다(표준 라이브러리만 쓴다).
"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORKFLOWS = ROOT / ".github" / "workflows"
SECRETS = ("ROBLOX_API_KEY", "ROBLOX_UNIVERSE_ID", "ROBLOX_PLACE_ID")


def read(name: str) -> str:
    return (WORKFLOWS / name).read_text(encoding="utf-8")


def block_keys(text: str, key: str) -> list[str]:
    """최상위 key: 블록 바로 아래(들여쓰기 2칸) 키 이름 목록."""
    lines = text.splitlines()
    keys: list[str] = []
    inside = False
    for line in lines:
        if re.match(rf"^{re.escape(key)}:\s*(#.*)?$", line):
            inside = True
            continue
        if inside:
            if line and not line.startswith(" ") and not line.startswith("#"):
                break
            match = re.match(r"^  ([A-Za-z_][\w-]*):", line)
            if match:
                keys.append(match.group(1))
    return keys


class PublishWorkflowTest(unittest.TestCase):
    def setUp(self):
        self.publish = read("publish.yml")
        self.ci = read("ci.yml")

    def test_manual_trigger_only(self):
        self.assertEqual(block_keys(self.publish, "on"), ["workflow_dispatch"])

    def test_reuses_ci_before_publishing(self):
        self.assertIn("workflow_call", block_keys(self.ci, "on"))
        self.assertRegex(self.publish, r"(?m)^  ci:\n    uses: \./\.github/workflows/ci\.yml\s*$")
        self.assertRegex(self.publish, r"(?m)^  publish:\n    needs: \[ci\]")

    def test_main_branch_only(self):
        self.assertRegex(
            self.publish,
            r"(?m)^  publish:\n    needs: \[ci\]\n(?:    #.*\n)*    if: github\.ref == 'refs/heads/main'\s*$",
        )

    def test_secrets_checked_before_publish(self):
        for name in SECRETS:
            self.assertIn(f"secrets.{name}", self.publish)
        self.assertIn("Missing repository secrets", self.publish)
        check = self.publish.index("name: Check secrets")
        upload = self.publish.index("name: Publish to Roblox")
        self.assertLess(check, upload)
        # 빠진 이름을 알린 뒤 실패한다: Check secrets 단계 안에 exit 1이 있다
        check_step = self.publish[check:upload]
        self.assertRegex(check_step, r"(?m)^\s+exit 1\s*$")
        self.assertIn('if [ -n "$missing" ]; then', check_step)
        # 세 이름을 돌며 빈 값을 찾는 판정 줄 자체도 고정한다 (3차 평가 #1)
        self.assertIn("for name in ROBLOX_API_KEY ROBLOX_UNIVERSE_ID ROBLOX_PLACE_ID; do", check_step)
        self.assertIn('if [ -z "${!name}" ]; then', check_step)

    def test_publish_fails_on_non_200(self):
        upload = self.publish[self.publish.index("name: Publish to Roblox") :]
        self.assertIn('test "$status" = "200"', upload)

    def test_api_key_not_printed(self):
        for line in self.publish.splitlines():
            stripped = line.strip()
            if stripped.startswith(("echo", "cat", "printf")):
                self.assertNotIn("ROBLOX_API_KEY", stripped, line)
        # 요청 헤더·환경 변수·명령 추적을 출력하는 옵션은 쓰지 않는다(키가 로그에 남을 수 있다)
        for forbidden in ("set -x", "bash -x", "--verbose", "printenv", "env |", "curl -v", "--trace", "xtrace", "|| true"):
            self.assertNotIn(forbidden, self.publish, forbidden)
        # 짧은 옵션 -v와 단독 env 줄도 쓰지 않는다 (2차 평가 #4)
        self.assertNotRegex(self.publish, r"(?m)\s-v(\s|\\|$)")
        self.assertNotRegex(self.publish, r"(?m)^\s*env\s*$")
        # 묶은 옵션(set -ex, bash -ex, curl -sv)과 env 파이프도 막는다 (3차 평가 #2)
        self.assertNotRegex(self.publish, r"\bset\s+-\w*x")
        self.assertNotRegex(self.publish, r"\bbash\s+-\w*x")
        self.assertNotRegex(self.publish, r"\bcurl\b[^\n]*\s-\w*v\w*(\s|\\|$)")
        self.assertNotRegex(self.publish, r"\benv\s*\|")
        # 키를 다른 변수에 옮겨 출력하는 길도 막는다: 키를 읽는 곳은 env 선언과 curl 헤더뿐이다
        uses = [line.strip() for line in self.publish.splitlines() if "ROBLOX_API_KEY" in line]
        allowed = (
            "ROBLOX_API_KEY: ${{ secrets.ROBLOX_API_KEY }}",
            "for name in ROBLOX_API_KEY ROBLOX_UNIVERSE_ID ROBLOX_PLACE_ID; do",
            '--header "x-api-key: $ROBLOX_API_KEY" \\',
        )
        for line in uses:
            if line.startswith("#"):
                continue
            self.assertIn(line, allowed, line)

    def test_publish_endpoint(self):
        self.assertIn(
            "https://apis.roblox.com/universes/v1/$ROBLOX_UNIVERSE_ID/places/$ROBLOX_PLACE_ID/versions?versionType=Published",
            self.publish,
        )
        self.assertIn('--header "x-api-key: $ROBLOX_API_KEY"', self.publish)


if __name__ == "__main__":
    unittest.main()
