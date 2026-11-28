# Error Handling

## Rule

실패할 수 있는 Roblox API 호출(DataStore, HTTP, 마켓플레이스 등)은 pcall로 감싸고, 실패를 호출자에게 값으로 돌려준다.
실패를 조용히 삼키지 않는다.

## DO

```lua
-- Good: 성공 여부와 결과를 함께 돌려주고, 맥락을 담아 경고한다
local function load(store: DataStore, userId: number): (boolean, any)
	local ok, result = pcall(function()
		return store:GetAsync(`player_{userId}`)
	end)
	if not ok then
		warn(`[PlayerStore] load failed userId={userId}: {result}`)
	end
	return ok, result
end
```

```lua
-- Good: 데이터 로드에 실패한 플레이어의 데이터는 저장하지 않는다 (빈 값으로 덮어쓰기 방지)
if not loaded[player] then
	return
end
```

- 부팅 단계(Init)의 오류는 잡지 않는다. 즉시 실패해야 원인이 보인다.
- 로그는 `[모듈이름] 무엇이 실패 key=value: 원인` 형식으로 쓴다.
- 폐기된 `wait`, `spawn`, `delay` 대신 `task.wait`, `task.spawn`, `task.delay`를 쓴다.

## DON'T

```lua
-- Bad: 실패를 삼킨다 — 데이터 유실을 아무도 모른다
pcall(function()
	store:SetAsync(key, data)
end)

-- Bad: 실패 시 기본값으로 진행 — 이후 저장에서 실제 데이터를 덮어쓴다
local ok, data = pcall(store.GetAsync, store, key)
local profile = if ok then data else {}
```

## Exceptions

없음.
