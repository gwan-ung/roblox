--!strict

-- 로그에 남길 클라이언트 값 요약 (Sprint 6 D-S6-5). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 문자열은 앞 maxLength자(UTF-8 문자 단위)까지만 남기고, 제어 문자(개행, 탭, C1, 줄·문단 구분자, 방향 제어)와
-- 따옴표·역슬래시를 이스케이프한다. 올바른 UTF-8이 아니면 바이트로 자르고 ASCII 밖의 바이트도 이스케이프한다.
-- 그래서 악성 인자가 로그에 가짜 줄을 만들거나 로그를 길게 채우지 못한다. 문자열이 아니면 타입 이름만 남긴다.

local LogText = {}

LogText.MAX_LENGTH = 32

local ESCAPES: { [string]: string } = {
	["\n"] = "\\n",
	["\r"] = "\\r",
	["\t"] = "\\t",
	['"'] = '\\"',
	["\\"] = "\\\\",
}

local function isHidden(code: number): boolean
	return code < 32
		or code == 127
		or (code >= 0x80 and code <= 0x9F)
		or code == 0x2028
		or code == 0x2029
		or (code >= 0x202A and code <= 0x202E)
		or (code >= 0x2066 and code <= 0x2069)
		or code == 0x061C -- 아랍 문자 표시(방향 제어)
		or (code >= 0x200B and code <= 0x200F) -- 폭 없는 공백·결합자, LRM·RLM (Sprint 11, tech-debt #16)
		or code == 0xFEFF -- BOM·폭 없는 줄바꿈 금지 공백
end

local function escapeChar(char: string): string
	local code = utf8.codepoint(char)
	if ESCAPES[char] then
		return ESCAPES[char]
	elseif not isHidden(code) then
		return char
	end
	return if code < 128 then string.format("\\%03d", code) else string.format("\\u{%X}", code)
end

local function escapeByte(char: string): string
	return ESCAPES[char] or string.format("\\%03d", string.byte(char))
end

-- "앞부분"(길이가 넘치면 ...(N chars)) 또는 타입 이름. 잘못된 maxLength는 기본값을 쓴다.
function LogText.describe(value: unknown, maxLength: number?): string
	if type(value) ~= "string" then
		return typeof(value)
	end
	local limit = if type(maxLength) == "number"
			and maxLength >= 0
			and maxLength < math.huge
		then math.floor(maxLength)
		else LogText.MAX_LENGTH
	local length = utf8.len(value)
	if length == nil then
		local shown = string.gsub(string.sub(value, 1, limit), '[%c"\\\128-\255]', escapeByte)
		return if #value > limit then `"{shown}"...({#value} bytes)` else `"{shown}"`
	end
	local cut = if length > limit
		then string.sub(value, 1, (utf8.offset(value, limit + 1) :: number) - 1)
		else value
	local shown = string.gsub(cut, utf8.charpattern, escapeChar)
	return if length > limit then `"{shown}"...({length} chars)` else `"{shown}"`
end

return table.freeze(LogText)
