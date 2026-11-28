# Sprint 6 평가 기록 — 안정화 (2026-11-28)

계약: [sprint-6-plan.md](sprint-6-plan.md). 평가는 매번 독립 컨텍스트 Evaluator(서브에이전트)가 했다.

## 판정 이력

| 차수 | 판정 | blocker / major / minor | 조치 |
|------|------|------------------------|------|
| 1차 | PASS | 0 / 3 / 6 | major 3과 minor 6(#1~#9)을 고쳤다. plan.md 변경 이력의 1차 수정 메모 |
| 2차 | PASS | 0 / 1 / 5 | N1(오래된 보류 데이터 폐기, major)과 minor N2~N6을 고쳤다. 2차 수정 메모 |
| 3차 | **PASS** | 0 / 0 / 3 | major가 없어 커밋했다. minor 3건은 tech-debt-tracker 16번으로 넘겼다 |

## 3차 평가에서 실행한 검증

- `python -m unittest discover -s tests -t . -p "test_*.py"`: 21개 OK
- `python scripts/luau/typecheck.py`: 통과
- `python scripts/luau/run_tests.py`: spec 21개 중 21개 통과
- `selene src`: 에러 0, 경고 0
- `stylua --check src`: 통과
- `rojo build -o build/game.rbxl`: 성공
- `python scripts/arch/check.py`: 위반 0
- `python scripts/gc/run_all.py`: ERROR 0
- 저장소 밖에서 돌린 검사
  - Lune 경합 프로브 P1~P9: 확인 저장 중 종료, 퇴장, 자동 저장이 겹치는 경우, 반복 재접속, 쓰기 간격
  - ProfileKeeper 뮤테이션 6종: 모두 테스트가 잡았다
  - LogText 입력 프로브 20종

## 3차 minor (tech-debt 16번)

1. 종료 중 오래된 보류의 확인 저장이 실패하면 open이 StoreError를 돌려준다. 그래서 `load failed` 경고와 킥이 나간다. 계약 5번은 Closing으로 조용히 끝내라고 한다. 데이터는 마지막 시도로 저장되므로 손실은 없다. 위치: ProfileKeeper.luau의 open, ProfileService.luau의 로드 실패 처리.
2. LogText가 U+061C, U+200B~U+200F, U+FEFF(방향 표시 문자, 폭 0 문자)를 이스케이프하지 않는다.
3. held.spec K7의 이름과 주석이 N1 이후 규칙과 맞지 않는다. 지금 규칙은 "오래된 보류는 확인 저장 뒤 이어받고, 락을 잃었으면 저장소를 읽는다"이다.

## Studio에서만 확인 가능한 항목 (실행하지 않았고, 통과로 치지 않았다)

1. 마지막 입력이 터치일 때 Shop 버튼 아래 면이 바닥에서 240 px 이상이다. 입력 종류가 바뀌면 다시 배치되고, 포인터·키 입력이 아닌 이벤트에는 움직이지 않는다.
2. 실제 DataStore 장애(해제 실패 → 보류 → 재접속)에서 킥 문구가 나온다. 복구 뒤에는 보류 데이터를 이어받는다.
3. 보류 세션이 있는 채로 서버를 종료하면 "shutdown save complete"가 나오거나, pending 경고가 나온다.
4. 1초에 10번 거부되는 요청을 보내면 경고가 1줄만 나온다. 개행이 든 인자는 `\n`으로 보인다.
5. 장벽 프롬프트의 서버 기본 문구가 "Cloud Forest — 1,500 Stardust" 형식이고, HUD 문구와 같은 형식이다.
6. 휘두르면 등불이 커졌다가 돌아온다. Terrain 검사 경고가 나온다. ShardDebug에 NaN을 넣으면 기본값을 쓴다.
