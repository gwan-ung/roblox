# 비공개 첫 게시와 실제 서버 확인 (2026-11-29)

## 게시

- 체험 "별을 훔치다"(universe 10779663276, place 102828332763883), 공개 범위 **비공개**.
- API 키: Creator Hub에서 `universe-places:write` 하나, 이 체험으로만 제한(Restrict by Experience), IP 0.0.0.0/0(GitHub Actions). 키 값은 GitHub Secrets `ROBLOX_API_KEY`에만 있다(사용자가 붙여 넣음).
- GitHub Secrets: `ROBLOX_API_KEY`, `ROBLOX_UNIVERSE_ID`, `ROBLOX_PLACE_ID`.
- Publish #1(41f471b): CI 통과, 업로드 HTTP 409 "Server is busy"(Studio에서 플레이스가 열려 있었음). Studio를 닫고 Publish #2: HTTP 200, **versionNumber 52**.
- 게시본은 저장소 빌드라 Studio에서만 넣었던 하늘 에셋 등은 빠진다.

## 실제 서버 확인 (사용자가 플레이, 에이전트가 절차 안내)

| # | 기기 | 확인 | 결과 |
|---|------|------|------|
| 1 | PC | 해변에서 시작, HUD, 음악(로파이 힙합) | 통과 |
| 2 | PC | ♪로 음악 끄기·켜기 | 통과 |
| 3 | PC | 조각 잡기(종소리), 관측소(다리 쪽)에서 환전(차임) | 통과 |
| 4 | PC | 나갔다 다시 들어와도 별가루 유지(저장) | 통과 |
| 5 | PC | 2분 뒤 순위 게시판에 내 이름 | 통과 |
| 6 | 휴대폰 | HUD·Shop·♪ 겹침 없음, 상점 끝까지 스크롤 | 통과 |
| 7 | 휴대폰 | 걸어 다닐 때 끊김 없음 | 통과 |

## 아직 보지 않은 것

- 서로 다른 계정 두 명이 같은 서버에서 순위 게시판에 함께 보이는지
- 게임패스(번호 0이라 상점에 없음), 공개 전환은 사용자 결정