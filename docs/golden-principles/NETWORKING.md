# Networking

## Rule

서버가 권한을 가진다. 클라이언트는 "하고 싶은 것"만 요청하고, 서버가 모든 인자를 검증한 뒤 결과를 정한다.

## DO

```lua
-- Good: 클라이언트는 의도만 보낸다 (src/shared/Net/Remotes.luau)
Remotes.event(Remotes.Names.BuyUpgrade):FireServer("Radius")
```

```lua
-- Good: 서버는 빈도, 타입, 존재 여부를 모두 확인하고 결과는 서버 값으로 정한다
-- (src/server/Services/ActionService.luau, PlayerActions.luau)
Remotes.event(Remotes.Names.BuyUpgrade).OnServerEvent:Connect(function(player: Player, axis: unknown)
	if not RateLimit.allow(limiter, player, Remotes.Names.BuyUpgrade, os.clock()) then
		return
	end
	if type(axis) ~= "string" or #axis > 64 then
		return
	end
	-- 가격과 잔액은 서버가 가진 Balance와 저장 데이터로 계산한다 (Economy.buyUpgrade)
end)
```

- Remote는 `src/shared/Net`에만 정의한다. 이름과 페이로드 타입을 한곳에서 관리한다.
- Remote 처리(`OnServerEvent`, `OnServerInvoke`)는 `server/Services`에 둔다.
- 서버 -> 클라이언트 알림은 RemoteEvent로 보낸다. 그 플레이어에게만 `FireClient`로 보내고 `FireAllClients`로 남의 데이터를 보내지 않는다.
  클라이언트는 받은 값을 표시에만 쓴다 (`src/server/Services/SyncService.luau`, `src/client/Controllers/HudController.luau`).

```lua
-- Good: 서버가 정한 값을 그 플레이어에게만 보낸다
Remotes.event(Remotes.Names.StateChanged):FireClient(player, snapshot(data))
-- Good: 클라이언트는 받은 스냅샷으로 화면만 그린다. 구매 가능 여부는 서버가 다시 판정한다
Remotes.event(Remotes.Names.StateChanged).OnClientEvent:Connect(render)
```

## DON'T

```lua
-- Bad: 클라이언트가 결과를 정한다 — 익스플로잇으로 임의 값을 보낼 수 있다
Remotes.AddCoins:FireServer(1000)
Remotes.SetHealth:FireServer(player, 100)

-- Bad: 인자를 검증 없이 사용
Remotes.Equip.OnServerEvent:Connect(function(player, tool)
	tool.Parent = player.Backpack
end)

-- Bad: 서버가 클라이언트를 기다린다 — 클라이언트가 응답하지 않으면 서버 스레드가 멈춘다
local answer = Remotes.Ask:InvokeClient(player)
```

- 코드 여기저기에서 `Instance.new("RemoteEvent")`로 Remote를 만들지 않는다.
- 클라이언트가 보낸 인스턴스 참조, 가격, 수량, 쿨다운 시간을 믿지 않는다.

## Exceptions

없음. 보안 배경은 `docs/SECURITY.md`.
