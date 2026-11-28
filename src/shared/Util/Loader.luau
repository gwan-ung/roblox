--!strict

local Lifecycle = require(script.Parent.Parent.Types.Lifecycle)

type Module = Lifecycle.Module

local Loader = {}

-- container 바로 아래의 ModuleScript를 이름순으로 불러와 Init -> Start 순서로 실행한다.
-- Init 오류는 그대로 전파해 부팅을 즉시 실패시킨다 (docs/golden-principles/ERROR_HANDLING.md).
function Loader.run(container: Instance?)
	if container == nil then
		return
	end

	local children = container:GetChildren()
	table.sort(children, function(a, b)
		return a.Name < b.Name
	end)

	local modules: { Module } = {}
	for _, child in children do
		if child:IsA("ModuleScript") then
			-- 동적 require는 이 파일에서만 허용된다 (tests/architecture/layers.json).
			table.insert(modules, (require :: any)(child))
		end
	end

	for _, module in modules do
		if module.Init then
			module.Init()
		end
	end

	for _, module in modules do
		if module.Start then
			task.spawn(module.Start)
		end
	end
end

return Loader
