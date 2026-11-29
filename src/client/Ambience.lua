--[[
	Ambience : immersion côté client (aucune autorité de jeu).
	  - ventilateurs animés (tag DCFan), s'arrêtent si l'équipement est en panne / éteint
	  - voyants clignotants (tag DCLed) selon l'état
	  - écrans de supervision (tag DCScreen) alimentés par la simulation en temps réel
	  - ambiance sonore (ventilation, bruits de serveurs) : renseigner les IDs dans SOUND_IDS
	Tout est limité à la distance de la caméra pour rester léger.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)

local Ambience = {}

-- IDs de sons à renseigner (Creator Store). Vide = silence : le système est prêt, les assets non fournis.
local SOUND_IDS = {
	serverHum = "",
	fanLoop = "",
	generator = "",
	alarm = "",
}

local FAN_RANGE = 75
local LED_RANGE = 90
local SCREEN_RANGE = 70

local fans, leds, screens = {}, {}, {}
local ledTimer = 0
local screenTimer = 0
local sounds = {}

local function track(set, tag)
	for _, i in ipairs(CollectionService:GetTagged(tag)) do
		set[i] = true
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(i)
		set[i] = true
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(i)
		set[i] = nil
	end)
end

-- Un ventilateur tourne si le serveur (ou l'équipement) associé est actif
local function fanRunning(part)
	local sid = part:GetAttribute("ServerId")
	local sim = Store.sim
	if sid and sim and sim.srv then
		local s = sim.srv[sid]
		return s == "ok" or s == "warn" or s == "idle"
	end
	local m = part:FindFirstAncestorOfClass("Model")
	local status = m and m:GetAttribute("Status")
	return status ~= "failed" and status ~= "offline"
end

local function makeSound(id, volume)
	if id == "" then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Looped = true
	s.Volume = 0
	s.Parent = SoundService
	s:Play()
	return { sound = s, max = volume }
end

local function updateScreens()
	local sim = Store.sim
	if not sim then
		return
	end
	local cam = Workspace.CurrentCamera
	for part in pairs(screens) do
		if part.Parent and (part.Position - cam.CFrame.Position).Magnitude < SCREEN_RANGE then
			local label = part:FindFirstChild("SurfaceGui") and part.SurfaceGui:FindFirstChild("Text")
			if label then
				local m = part:FindFirstAncestorOfClass("Model")
				local roomIdx = m and m:GetAttribute("Room") or 1
				local room = sim.rooms and sim.rooms[roomIdx]
				local mark = sim.overall == "error" and "ALERTE" or (sim.overall == "warn" and "ATTENTION" or "NOMINAL")
				label.Text = string.format(
					"NOC | SALLE %d | %s\nTemp  %s\nPower %s / %s\nSRV   %d/%d en ligne\nBW    %s\nRev   %s/h",
					roomIdx, mark,
					room and Util.formatTemp(room.temp) or "--",
					Util.formatPower(sim.power.demandW), Util.formatPower(sim.power.supplyW),
					sim.servers.online, sim.servers.total,
					Util.formatBandwidth(sim.cap.bw),
					Util.formatMoney(sim.revenueH)
				)
				label.TextColor3 = sim.overall == "error" and Color3.fromRGB(255, 90, 90) or (sim.overall == "warn" and Color3.fromRGB(255, 190, 60) or Color3.fromRGB(80, 235, 190))
				-- Graphique animé : charge de calcul, électricité, température, réseau
				local gui = part:FindFirstChild("SurfaceGui")
				local powerFrac = sim.power.supplyW > 0 and sim.power.demandW / sim.power.supplyW or 0
				local netFrac = sim.cap.bw > 0 and sim.used.bw / sim.cap.bw or 0
				local values = { sim.util, powerFrac, room and (room.temp - 18) / 50 or 0, netFrac }
				for i = 1, 4 do
					local bar = gui and gui:FindFirstChild("Bar" .. i)
					if bar then
						local v = math.clamp(values[i], 0.05, 1)
						TweenService:Create(bar, TweenInfo.new(0.8, Enum.EasingStyle.Quad), { Size = UDim2.new(0.065, 0, v * 0.8, 0) }):Play()
					end
				end
			end
		end
	end
end

function Ambience.start()
	track(fans, "DCFan")
	track(leds, "DCLed")
	track(screens, "DCScreen")

	sounds.hum = makeSound(SOUND_IDS.serverHum, 0.5)
	sounds.fan = makeSound(SOUND_IDS.fanLoop, 0.4)

	local fanAccum = 0
	local lastNear = 0
	RunService.Heartbeat:Connect(function(rawDt)
		local cam = Workspace.CurrentCamera
		if not cam then
			return
		end
		-- Les ventilateurs sont animés à ~30 Hz : suffisant à l'oeil et deux fois moins coûteux
		fanAccum += rawDt
		local dt = fanAccum
		local stepFans = fanAccum >= 1 / 30
		if stepFans then
			fanAccum = 0
		end
		local camPos = cam.CFrame.Position
		local nearFans = 0
		for part in pairs(fans) do
			if stepFans and part.Parent and (part.Position - camPos).Magnitude < FAN_RANGE then
				if fanRunning(part) then
					local speed = part:GetAttribute("FanSpeed") or 12
					if part:GetAttribute("FanAxis") == "X" then
						part.CFrame = part.CFrame * CFrame.Angles(speed * dt, 0, 0)
					else
						part.CFrame = part.CFrame * CFrame.Angles(0, 0, speed * dt)
					end
					nearFans += 1
				end
			end
		end

		ledTimer += rawDt
		if ledTimer >= 0.12 then
			ledTimer = 0
			for part in pairs(leds) do
				if part.Parent and (part.Position - camPos).Magnitude < LED_RANGE then
					local base = part:GetAttribute("LedBase")
					local status = part:GetAttribute("LedStatus")
					if base then
						if status == "failed" then
							part.Color = (math.floor(os.clock() * 4) % 2 == 0) and base or Color3.fromRGB(60, 10, 10)
						elseif status == "offline" then
							part.Color = Color3.fromRGB(60, 60, 70)
						elseif part:GetAttribute("Activity") and math.random() < 0.35 then
							-- Activité disque / réseau : scintillement
							part.Color = (math.random() < 0.5) and base or base:Lerp(Color3.new(0, 0, 0), 0.8)
						else
							part.Color = base
						end
					end
				end
			end
		end

		screenTimer += rawDt
		if screenTimer >= 1 then
			screenTimer = 0
			updateScreens()
		end

		-- Volume sonore proportionnel au nombre de ventilateurs proches
		if stepFans then
			lastNear = nearFans
		end
		local vol = math.clamp(lastNear / 40, 0, 1)
		for _, s in pairs(sounds) do
			if s then
				s.sound.Volume = s.max * vol
			end
		end
	end)
end

return Ambience
