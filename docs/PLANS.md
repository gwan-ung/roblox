# Plans

여러 파일에 걸친 기능이나 구조 변경은 실행 계획(ExecPlan)을 먼저 쓴다. 버그 수정, 작은 추가, 설정 변경에는 쓰지 않는다.

## 위치와 수명

- 진행 중: `docs/exec-plans/active/` 아래 기능별 파일 하나
- 끝나면 회고를 채워 `docs/exec-plans/completed/`로 `git mv`
- 알려진 빚: `docs/exec-plans/tech-debt-tracker.md`

## 요건

- 자기완결: 이 저장소를 처음 보는 에이전트가 계획만 읽고 구현할 수 있다
- 살아 있는 문서: 진행, 발견, 결정을 그때그때 갱신한다
- 재시작 가능: 계획 파일만으로 이어서 작업할 수 있다

## 필수 섹션

```markdown
# <행동 중심의 짧은 제목>

## Purpose / Big Picture        사용자가 얻는 것, 동작을 확인하는 방법
## Progress                     - [x] (날짜) 끝낸 단계 / - [ ] 남은 단계
## Surprises & Discoveries      관찰과 근거
## Decision Log                 결정, 이유, 날짜/작성자
## Outcomes & Retrospective     결과, 남은 차이, 배운 점
## Context and Orientation      현재 상태 (독자는 아무것도 모른다고 가정)
## Plan of Work                 고칠 파일과 순서
## Concrete Steps               정확한 명령과 기대 출력
## Validation and Acceptance    관찰 가능한 동작으로 쓴 완료 기준
## Idempotence and Recovery     반복 가능 여부, 되돌리는 방법
## Interfaces and Dependencies  쓸 모듈과 함수 시그니처
```

## 하네스 워크플로우와의 관계

spec, sprint contract, 평가 체크리스트, 핸드오프는 `.claude/harness/`에 둔다. 그것들은 한 스프린트의 합의와 판정 기록이고,
ExecPlan은 여러 세션에 걸친 구현 과정의 기록이다. 계약의 완료 조건을 ExecPlan의 Validation and Acceptance에 그대로 옮긴다.
