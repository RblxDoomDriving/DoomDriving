--!strict
-- DEV (temporal): recibe los cambios del panel F2. Solo existe en Studio: en un servidor publicado no se crea
-- el remote, y aunque existiera, el handler lo rechaza. Para quitarlo, ver shared/Tune.luau.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Tune = require(ReplicatedStorage.Shared.Tune)

local DevTune = {}

function DevTune.start(onChanged: (key: string) -> ())
	if not RunService:IsStudio() then
		return
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "DevTune"
	remote.OnServerEvent:Connect(function(_player, key: unknown, value: unknown)
		if not RunService:IsStudio() or type(key) ~= "string" or type(value) ~= "number" or value ~= value then
			return
		end
		local def = Tune.def(key)
		if not def or not def.server then
			return
		end
		Tune.v[key] = math.clamp(value, def.min, def.max)
		onChanged(key)
	end)
	remote.Parent = ReplicatedStorage:WaitForChild("Remotes")
end

return DevTune
