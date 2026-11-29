--!strict

-- LogText 테스트 (Sprint 6, 2차 평가 #3): 로그에 실제 개행이나 제어 문자가 들어가지 않는다.
local LogText = require("./LogText")

local function hasControl(text: string): boolean
	return string.find(text, "%c") ~= nil
end

-- 개행·탭·캐리지 리턴은 눈에 보이는 이스케이프로 바뀐다
local injected = LogText.describe("a\n[ActionService] fake\tline\r")
assert(not hasControl(injected), `제어 문자 남음: {injected}`)
assert(injected == '"a\\n[ActionService] fake\\tline\\r"', `개행 이스케이프 {injected}`)

-- 그 밖의 제어 문자는 \ddd로
local bell = LogText.describe("x\7y\0z")
assert(not hasControl(bell) and bell == '"x\\007y\\000z"', `기타 제어 문자 {bell}`)

-- 따옴표와 역슬래시도 이스케이프해 문자열 경계를 흐리지 못한다
assert(LogText.describe('say "hi" \\') == '"say \\"hi\\" \\\\"', "따옴표·역슬래시")

-- 길이 제한: 앞 32자만, 전체 길이 표시
local long = LogText.describe(string.rep("a", 10000))
assert(long == `"{string.rep("a", 32)}"...(10000 chars)`, `긴 문자열 {string.sub(long, 1, 50)}`)
assert(
	LogText.describe(string.rep("b", 32)) == `"{string.rep("b", 32)}"`,
	"정확히 32자는 자르지 않는다"
)
assert(LogText.describe("abcdef", 3) == '"abc"...(6 chars)', "길이 인자")

-- 자른 뒤에 이스케이프하므로 결과 길이가 예측 가능하다 (개행 32개 → \n 32개)
local newlines = LogText.describe(string.rep("\n", 100))
assert(not hasControl(newlines) and #newlines <= 2 + 64 + 20, `개행 100개 {#newlines}`)

-- 문자열이 아니면 타입 이름만
for _, value in { 5, true, {}, nil, 0 / 0 } :: { any } do
	local described = LogText.describe(value)
	assert(described == typeof(value), `타입 이름 {described}`)
end
assert(LogText.describe("") == '""', "빈 문자열")

-- 3차 평가 N4: 문자 단위로 잘라 UTF-8을 깨지 않는다. 유니코드 줄 구분·방향 제어도 이스케이프한다
local korean = LogText.describe(string.rep("가", 40))
assert(korean == `"{string.rep("가", 32)}"...(40 chars)`, `한글 자르기 {korean}`)
assert(utf8.len(korean) ~= nil, "자른 결과가 올바른 UTF-8")
local hidden = LogText.describe("a\u{85}b\u{2028}c\u{202E}d\u{2066}e")
assert(hidden == '"a\\u{85}b\\u{2028}c\\u{202E}d\\u{2066}e"', `유니코드 제어 {hidden}`)
-- Sprint 11 (tech-debt #16): 방향 표시·폭 없는 문자도 이스케이프한다
local invisible = LogText.describe("a\u{61C}b\u{200B}c\u{200D}d\u{200F}e\u{FEFF}f")
assert(
	invisible == '"a\\u{61C}b\\u{200B}c\\u{200D}d\\u{200F}e\\u{FEFF}f"',
	`보이지 않는 문자 {invisible}`
)
assert(
	LogText.describe("\u{200A}") == '"\u{200A}"',
	"U+200A(머리카락 공백)는 범위 밖이라 그대로"
)
assert(
	LogText.describe("별가루 ✨") == '"별가루 ✨"',
	"보이는 유니코드는 그대로"
)
-- 올바르지 않은 UTF-8은 바이트로 자르고 ASCII 밖 바이트를 \ddd로
local broken = LogText.describe("ok\255\254")
assert(broken == '"ok\\255\\254"', `깨진 UTF-8 {broken}`)
assert(
	LogText.describe(string.rep("x", 40) .. "\255") == `"{string.rep("x", 32)}"...(41 bytes)`,
	"깨진 UTF-8 길이"
)
-- 잘못된 maxLength는 기본값
for _, bad in { -1, 0 / 0, math.huge } do
	assert(
		LogText.describe(string.rep("c", 40), bad) == `"{string.rep("c", 32)}"...(40 chars)`,
		`maxLength {bad}`
	)
end
assert(LogText.describe("abc", 0) == '""...(3 chars)', "maxLength 0")
