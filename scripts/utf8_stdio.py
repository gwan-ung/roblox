"""하네스 진입점의 표준 출력을 UTF-8로 고정한다.

Windows에서 출력이 파이프·파일로 가면 Python은 로캘 인코딩(cp949 등)으로 쓴다. 그러면 `—` 같은 문자에서
UnicodeEncodeError로 크래시하거나, 한국어가 UTF-8로 읽는 쪽(에이전트)에게 깨져 보인다.
모든 진입점은 출력 전에 use_utf8()을 한 번 부른다. 쓸 수 없는 문자는 크래시 대신 치환한다.
"""

from __future__ import annotations

import io
import sys


def use_utf8() -> None:
    for stream in (sys.stdout, sys.stderr):
        # pythonw 등에서는 None이고, 테스트가 바꿔 끼운 스트림에는 reconfigure가 없을 수 있다.
        if isinstance(stream, io.TextIOWrapper):
            stream.reconfigure(encoding="utf-8", errors="replace")
