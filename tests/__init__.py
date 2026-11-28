"""`python -m unittest discover -s tests -t .`는 테스트를 모으며 이 패키지를 먼저 import한다.

여기서 출력을 UTF-8로 고정해, 한국어가 담긴 실패 메시지가 파이프·파일에서도 읽히게 한다 (scripts/utf8_stdio.py).
"""

from scripts.utf8_stdio import use_utf8

use_utf8()
