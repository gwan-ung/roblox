# Sprint Contract — Sprint 15 소리와 음악 — 2026-11-29

> 상태: **sign-off됨 — 2026-11-29 (사용자)**
> 근거: [spec.md](spec.md)(2026-11-29 sign-off, 결정 Q1~Q5, S1~S7). 이전 스프린트: [archive/sprint-14-plan.md](archive/sprint-14-plan.md)

## 목표 (1문장)

구역·보너스 섬에 맞는 배경 음악(2초 크로스페이드, ♪로 끄기)과 새 효과음 4곳이 설정 번호로 켜지고, 번호가 모두 0이면 지금과 똑같이 동작한다.

## 이번 계약에서 정하는 것 (Planner 권고, sign-off 때 함께 확인)

| # | 결정 | 이유 |
|---|------|------|
| D-S15-1 | 번호 설정은 새 `shared/Config/Audio`: `Music = { Beach, CloudForest, AuroraPlateau, BonusIsland }`(모두 0), `MusicVolume = 0.3`, `Fade = 2`, `Effects = { Catch, ShowerWarning, PortalEnter, Convert, Upgrade, Unlock, BagFull }`(모두 0). 기존 3개의 내장 소리 기본값과 음량은 `ArtConfig.Sounds`에 그대로 둔다 | 사용자가 번호만 바꾸는 파일 하나. Passes와 같은 방식 |
| D-S15-2 | 고르기 규칙은 새 순수 모듈 `client/UI/AudioModel`: `trackFor(audio, place, startZone) -> number`(0이면 없음), `hasMusic(audio)`, `effectFor(names, remote, code, gained) -> string?`, `bagJustFilled(previous: boolean?, now: boolean) -> boolean`, `soundUrl(id, fallback: string?) -> string?`. 번호 검사는 양의 정수만(그 밖은 0) | spec TC1~TC7을 Lune으로 |
| D-S15-3 | 지금 곳은 기존 `Ambience.place(WorldLayout, 위치, 이전, ArtConfig.DefaultPlace)`(구역 이름 또는 BonusIsland)를 그대로 쓴다. 새 `client/Controllers/MusicController`가 0.25초마다 곳을 보고 곡을 정한다. 곡마다 Sound 하나를 처음 필요할 때 만들어 재사용(Looped, SoundService 아래, 이 화면에서만). 크로스페이드는 TweenService로 이전 곡 음량 → 0(그 뒤 Pause), 새 곡 0 → 0.3 | spec S1·S2. AmbienceController와 같은 판단·간격 |
| D-S15-4 | ♪ 버튼은 MusicController가 만들고 `HudController.views().ShopButton`의 자식으로 Shop 버튼 왼쪽(8 px 간격, 44×44)에 둔다. Shop 버튼이 터치 위치로 옮겨지면 함께 옮겨진다. `HudLayout.SHOP`에 `Music = { Width = 44, Gap = 8 }`을 더하고 `shopBoxes`가 버튼 둘을 함께 덮게 넓혀 첫 접속 안내 상자가 ♪도 피하게 한다(기존 실제 기기 11종 검사가 그대로 통과해야 한다). 음악 번호가 없으면 ♪를 만들지 않는다 | spec S3. HUD 겹침 규칙을 한곳에서 |
| D-S15-5 | 효과음은 기존 `SoundController`를 넓힌다: 소리마다 `AudioModel.soundUrl(Audio.Effects[name], ArtConfig 기본값)`으로 주소를 정해 Sound를 만든다(주소가 없으면 만들지 않음). ActionResult는 `AudioModel.effectFor`로, 가방 가득은 StateChanged 스냅샷을 `HudModel.build`(큰 가방 칸 포함, HudController와 같은 계산)로 BagFull을 구해 `bagJustFilled`로 판단 | spec S4·S5. 소리 한곳 |
| D-S15-6 | 불러오기 실패: Sound를 만든 뒤 `task.spawn`으로 `ContentProvider:PreloadAsync({sound}, callback)`을 pcall로 부르고, 실패 상태면 `[Audio] failed to load {name}` 경고 한 번. 그 소리는 이후 재생하지 않는다 | spec S6 |

## 작업 단위와 완료 조건

| # | 작업 | 검증 |
|---|------|------|
| 1 | `Audio` 설정 + `AudioModel` + spec | TC1~TC7 |
| 2 | HudLayout.SHOP Music + shopBoxes 넓히기 + spec(기존 기기 검사 통과) | HudLayout spec |
| 3 | MusicController(곳 → 곡, 크로스페이드, ♪) | Studio(임시 번호) |
| 4 | SoundController 넓히기(새 4곳, 기존 3개 번호 대체, 실패 경고) | Studio |
| 5 | 문서: setup.md "소리와 음악" 절(곡 고르기·번호 넣기·라이선스·확인 절차 S-1~S-6), 기획 문서, QUALITY_SCORE | 문서 |
| 6 | 격리 평가 → Studio 플레이 테스트(에이전트, 임시 번호는 내장 소리로 넣었다가 되돌림) | 평가 PASS, 절차 기록 |

## 테스트 케이스

spec TC1~TC7. 더해서:

8. 회귀: 번호가 모두 0일 때 `hasMusic` false, 기존 3개 효과음 주소는 지금의 내장 소리 그대로, 새 4개는 nil.
9. shopBoxes가 Shop + ♪ 폭을 덮고, 실제 기기 11종·태블릿·데스크톱 안내 상자 검사가 그대로 통과한다.

### Studio 절차 (setup.md에 추가)

| # | 절차 | 기대 |
|---|------|------|
| S-1 | 번호 모두 0으로 플레이 | 음악 없음, ♪ 없음, 기존 효과음 그대로, 경고 없음 |
| S-2 | 임시 번호로 해변 → 구름숲 이동 | 해변 곡 → 2초에 걸쳐 구름숲 곡 |
| S-3 | 보너스 포털 들어가기·돌아오기 | 섬 곡 → 구역 곡 |
| S-4 | ♪ 누르기 두 번 | 꺼짐(효과음은 그대로) → 켜짐 |
| S-5 | 환전, 업그레이드, 해금, 가방 가득 | 각 효과음 한 번(가득인 채 휘두르기에는 없음) |
| S-6 | 잘못된 번호(예: 1) | 경고 한 번, 소리 없이 계속 |

## 하드 임계값

- 크로스페이드 2초(±0.25초), 음악 음량 0.3
- 서버 코드·저장 데이터·Remote 변경 0건
- 품질: selene 에러·경고 0, stylua 통과, typecheck 통과, 경계 테스트·Lune spec 전부 통과, rojo build 성공, gc ERROR 0, 파일당 300줄 이하
- 터치 대상 44 px 이상
- 평가: 격리 Evaluator PASS, major 0

## Out of Scope

- spec Out of Scope 그대로

## 비기능 요구

- 클라이언트에서만 재생. Sound는 곡·소리마다 한 번 만들어 재사용
- ContentProvider 호출은 pcall, 실패는 경고
- `layers.json`과 `known-violations.json`은 바꾸지 않는다

## 변경 이력

- 2026-11-29: 구현 메모(계약 변경 아님).
  - D-S15-2: `AudioModel.trackFor(audio, place, zone, startZone)`에 섬에 들어가기 전 마지막 구역(zone)을 넘긴다(spec TC2 "섬 번호 0 → 그 구역 곡"). AudioModel.spec은 Remotes를 Lune에서 부를 수 없어 같은 이름 문자열을 쓴다.
  - D-S15-4: shopBoxes가 ♪까지 넓어져 3차 평가 #2의 줄이기 검사 크기를 648×260 → 700×300으로 옮겼다(같은 의도: Stats 오른쪽 위, 폭 240). 실제 기기 11종 검사는 그대로 통과.
  - ♪ 꺼짐 표시는 글자 투명도 0.55 + 흐린 바탕색.
  - SoundController는 StateChanged를 Init에서 구독한다(기존 효과음 구독과 같은 자리).
- 2026-11-29: 1차 평가(PASS, major 0 / minor 7) 후 수정 메모. #2 불러오기 확인은 번호로 고른 소리만(내장 소리는 이전과 같이). #3 BONUS_PLACE = Ambience.ISLAND, Audio.Music 키 = ArtConfig.Places 검사. #5 spec S3 문구를 계약(Shop 버튼 왼쪽)에 맞췄다. 음악 실패 경고는 번호로 나온다(곡 번호가 설정의 이름보다 찾기 쉽다). #6 648×260 결과 고정. #7 setup.md에 번호 칸은 양의 정수만 받는다고 적었다. Studio 확인은 에이전트가 MusicController의 주소를 내장 소리로 잠시 바꿔 하고 되돌린다(작업 6의 "임시 번호" 대신). 남긴 것: #1 음악이 없어도 안내 상자가 ♪ 자리를 피한다(계약 D-S15-4대로, 실제 기기 목록 밖 크기만 영향), #4 불러오기 확인 중복(다음 정리 때).