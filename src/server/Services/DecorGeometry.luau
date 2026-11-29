--!strict

-- 장식 기하 도구 (.claude/harness/plan.md Sprint 10 D-S10-1). 순수 모듈이다: require를 하지 않고 Roblox API를 쓰지 않는다.
-- 파트 만들기(원점 기준), 회전을 포함한 경계 상자, 수평 사각형 계산. DecorShapes·DecorProps·DecorPlan이 인자로 받아 쓴다.

export type Vector = { X: number, Y: number, Z: number }
export type Color = { R: number, G: number, B: number }
export type Light = { Color: Color, Brightness: number, Range: number }
export type DecorPart = {
	Position: Vector,
	Size: Vector,
	Rotation: Vector, -- 도 단위 Orientation (Y, X, Z 순서로 적용)
	Color: Color,
	Material: string,
	Transparency: number,
	Shape: string?, -- Enum.PartType 이름. 없으면 Block
	Light: Light?,
}
export type Rect = { MinX: number, MaxX: number, MinZ: number, MaxZ: number }
export type Options = { Rot: Vector?, Trans: number?, Shape: string?, Light: Light? }

local DecorGeometry = {}

function DecorGeometry.v(x: number, y: number, z: number): Vector
	return { X = x, Y = y, Z = z }
end

function DecorGeometry.c(r: number, g: number, b: number): Color
	return { R = r, G = g, B = b }
end

DecorGeometry.UPRIGHT = DecorGeometry.v(0, 0, 90) -- 원기둥(축이 X)을 세운다

function DecorGeometry.part(
	position: Vector,
	size: Vector,
	color: Color,
	material: string,
	options: Options?
): DecorPart
	local o: Options = options or {}
	return {
		Position = position,
		Size = size,
		Rotation = o.Rot or DecorGeometry.v(0, 0, 0),
		Color = color,
		Material = material,
		Transparency = o.Trans or 0,
		Shape = o.Shape,
		Light = o.Light,
	}
end

function DecorGeometry.ball(
	position: Vector,
	size: number,
	color: Color,
	material: string,
	options: Options?
): DecorPart
	local o: Options = options or {}
	o.Shape = "Ball"
	return DecorGeometry.part(position, DecorGeometry.v(size, size, size), color, material, o)
end

-- Orientation(도, Y→X→Z 순서) 회전 행렬
local function rotation(r: Vector): { { number } }
	local x, y, z = math.rad(r.X), math.rad(r.Y), math.rad(r.Z)
	local cx, sx, cy, sy, cz, sz =
		math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	local ry = { { cy, 0, sy }, { 0, 1, 0 }, { -sy, 0, cy } }
	local rx = { { 1, 0, 0 }, { 0, cx, -sx }, { 0, sx, cx } }
	local rz = { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } }
	local function mul(a: { { number } }, b: { { number } }): { { number } }
		local m = {}
		for i = 1, 3 do
			m[i] = {}
			for j = 1, 3 do
				m[i][j] = a[i][1] * b[1][j] + a[i][2] * b[2][j] + a[i][3] * b[3][j]
			end
		end
		return m
	end
	return mul(mul(ry, rx), rz)
end

-- 파트의 축 정렬 경계 상자(회전 포함). 구·원기둥도 상자로 보므로 실제보다 크거나 같다.
function DecorGeometry.bounds(part: any): (Vector, Vector)
	local m = rotation(part.Rotation)
	local h = { part.Size.X / 2, part.Size.Y / 2, part.Size.Z / 2 }
	local e = {}
	for i = 1, 3 do
		e[i] = math.abs(m[i][1]) * h[1] + math.abs(m[i][2]) * h[2] + math.abs(m[i][3]) * h[3]
	end
	local p = part.Position
	return { X = p.X - e[1], Y = p.Y - e[2], Z = p.Z - e[3] }, {
		X = p.X + e[1],
		Y = p.Y + e[2],
		Z = p.Z + e[3],
	}
end

-- 파트 묶음 전체의 경계 상자
function DecorGeometry.itemBounds(parts: { any }): (Vector, Vector)
	local lo = { X = math.huge, Y = math.huge, Z = math.huge }
	local hi = { X = -math.huge, Y = -math.huge, Z = -math.huge }
	for _, part in parts do
		local a, b = DecorGeometry.bounds(part)
		lo = { X = math.min(lo.X, a.X), Y = math.min(lo.Y, a.Y), Z = math.min(lo.Z, a.Z) }
		hi = { X = math.max(hi.X, b.X), Y = math.max(hi.Y, b.Y), Z = math.max(hi.Z, b.Z) }
	end
	return lo, hi
end

-- 파트 묶음의 수평 사각형
function DecorGeometry.footprint(parts: { any }): Rect
	local lo, hi = DecorGeometry.itemBounds(parts)
	return { MinX = lo.X, MaxX = hi.X, MinZ = lo.Z, MaxZ = hi.Z }
end

-- 상자 { Center, Size }의 수평 사각형. grow만큼 넓힌다(음수면 줄인다).
function DecorGeometry.boxRect(box: any, grow: number): Rect
	local c, s = box.Center, box.Size
	return {
		MinX = c.X - s.X / 2 - grow,
		MaxX = c.X + s.X / 2 + grow,
		MinZ = c.Z - s.Z / 2 - grow,
		MaxZ = c.Z + s.Z / 2 + grow,
	}
end

function DecorGeometry.overlaps(a: Rect, b: Rect): boolean
	return a.MinX < b.MaxX and b.MinX < a.MaxX and a.MinZ < b.MaxZ and b.MinZ < a.MaxZ
end

function DecorGeometry.offsetRect(rect: Rect, x: number, z: number): Rect
	return { MinX = rect.MinX + x, MaxX = rect.MaxX + x, MinZ = rect.MinZ + z, MaxZ = rect.MaxZ + z }
end

-- 점에서 사각형까지 수평 거리
function DecorGeometry.rectDistance(rect: Rect, x: number, z: number): number
	local dx = math.max(rect.MinX - x, 0, x - rect.MaxX)
	local dz = math.max(rect.MinZ - z, 0, z - rect.MaxZ)
	return math.sqrt(dx * dx + dz * dz)
end

-- 원점 기준 파트 묶음을 (x, y, z)로 옮긴 새 목록
function DecorGeometry.moved(parts: { any }, x: number, y: number, z: number): { any }
	local result = {}
	for _, part in parts do
		local copy = table.clone(part)
		copy.Position =
			{ X = part.Position.X + x, Y = part.Position.Y + y, Z = part.Position.Z + z }
		table.insert(result, copy)
	end
	return result
end

return table.freeze(DecorGeometry)
