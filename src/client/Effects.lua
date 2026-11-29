--[[
	Effects : petites animations "jeu vidéo" côté client (aucune autorité de jeu, très léger).
	  - apparition en rebond des équipements construits ou installés + étincelles
	  - texte flottant "+$" au-dessus des racks quand les revenus tombent
	  - texte "-$" lors d'un achat
	  - bannière et confettis lors d'une montée de niveau
	Les effets ne tournent que près de la caméra et sont plafonnés (1 popup / 3 s).
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Config)
local Util = require(Shared.Util)
local Palette = require(Shared.Palette)
local Tiers = require(Shared.Tiers)
local Store = require(Shared.ClientCore.Store)

local Effects = {}

local gui
local buildConn
local watchedPlot
local quietUntil = 0
local lastTier
local lastMoney
local lastIncomePopup = 0

--------------------------------------------------------------------------------
-- Particules
--------------------------------------------------------------------------------
local function burst(pos, color, count, speed, size)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Transparency = 1
	p.Size = Vector3.new(1, 1, 1)
	p.Position = pos
	p.Parent = Workspace
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Lifetime = NumberRange.new(0.7, 1.3)
	e.Speed = NumberRange.new(speed * 0.6, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -20, 0)
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	e.LightEmission = 0.6
	e.Color = color
	e.Parent = p
	e:Emit(count)
	Debris:AddItem(p, 2)
end

local RAINBOW = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Palette.coral),
	ColorSequenceKeypoint.new(0.25, Palette.yellow),
	ColorSequenceKeypoint.new(0.5, Palette.mint),
	ColorSequenceKeypoint.new(0.75, Palette.sky),
	ColorSequenceKeypoint.new(1, Palette.violet),
})

--------------------------------------------------------------------------------
-- Équipements : apparition en rebond
--------------------------------------------------------------------------------
local function popIn(model)
	local ok = pcall(function()
		model:ScaleTo(0.05)
	end)
	if not ok then
		return
	end
	local v = Instance.new("NumberValue")
	v.Value = 0.05
	v.Changed:Connect(function(x)
		if model.Parent then
			pcall(function()
				model:ScaleTo(math.max(0.05, x))
			end)
		end
	end)
	local tw = TweenService:Create(v, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	tw.Completed:Connect(function()
		pcall(function()
			model:ScaleTo(1)
		end)
		v:Destroy()
	end)
	tw:Play()
	local root = model.PrimaryPart
	if root then
		burst(root.Position + Vector3.new(0, 4, 0), ColorSequence.new(Palette.yellow, Palette.mint), 14, 14, 0.9)
	end
end

local function watchPlot()
	local ctx = Store.ctx
	if not ctx then
		return
	end
	if watchedPlot == ctx.plotIndex then
		return
	end
	watchedPlot = ctx.plotIndex
	if buildConn then
		buildConn:Disconnect()
		buildConn = nil
	end
	quietUntil = os.clock() + 4 -- ignore les modèles présents au chargement
	task.spawn(function()
		local plots = Workspace:WaitForChild("Plots", 30)
		local folder = plots and plots:WaitForChild("Plot_" .. ctx.plotIndex, 30)
		local buildings = folder and folder:WaitForChild("Buildings", 30)
		if not buildings or watchedPlot ~= ctx.plotIndex then
			return
		end
		buildConn = buildings.ChildAdded:Connect(function(model)
			if os.clock() > quietUntil and model:IsA("Model") then
				task.defer(popIn, model)
			end
		end)
	end)
end

--------------------------------------------------------------------------------
-- Textes flottants
--------------------------------------------------------------------------------
local function floatingText(anchorPos, text, color)
	local a = Instance.new("Part")
	a.Anchored = true
	a.CanCollide = false
	a.CanQuery = false
	a.Transparency = 1
	a.Size = Vector3.new(1, 1, 1)
	a.Position = anchorPos
	a.Parent = Workspace
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(160, 44)
	b.AlwaysOnTop = true
	b.MaxDistance = 160
	b.StudsOffsetWorldSpace = Vector3.new(0, 0, 0)
	b.Parent = a
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextSize = 28
	t.Text = text
	t.TextColor3 = color
	t.TextStrokeColor3 = Palette.ink
	t.TextStrokeTransparency = 0.35
	t.Parent = b
	TweenService:Create(b, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffsetWorldSpace = Vector3.new(0, 7, 0) }):Play()
	TweenService:Create(t, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(a, 1.8)
end

local function pickRack()
	local ctx = Store.ctx
	if not ctx then
		return nil
	end
	local plots = Workspace:FindFirstChild("Plots")
	local folder = plots and plots:FindFirstChild("Plot_" .. ctx.plotIndex)
	local buildings = folder and folder:FindFirstChild("Buildings")
	if not buildings then
		return nil
	end
	local cam = Workspace.CurrentCamera
	local candidates = {}
	for _, m in ipairs(buildings:GetChildren()) do
		local item = m:GetAttribute("Item")
		if item and string.sub(item, 1, 5) == "rack_" and m.PrimaryPart and (m.PrimaryPart.Position - cam.CFrame.Position).Magnitude < 140 then
			table.insert(candidates, m)
		end
	end
	if #candidates == 0 then
		return nil
	end
	return candidates[math.random(1, #candidates)]
end

--------------------------------------------------------------------------------
-- Interface d'effets (bannière, popups d'achat)
--------------------------------------------------------------------------------
local function ensureGui()
	if gui and gui.Parent then
		return gui
	end
	gui = Instance.new("ScreenGui")
	gui.Name = "DCTEffects"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 20
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return gui
end

local function spendPopup(amount)
	local g = ensureGui()
	local t = Instance.new("TextLabel")
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position = UDim2.new(0.5, 0, 0.18, 0)
	t.Size = UDim2.fromOffset(240, 40)
	t.BackgroundTransparency = 1
	t.Font = Enum.Font.FredokaOne
	t.TextSize = 30
	t.TextColor3 = Palette.coral
	t.TextStrokeColor3 = Palette.cream
	t.TextStrokeTransparency = 0.2
	t.Text = "-" .. Util.formatMoney(amount)
	t.Parent = g
	TweenService:Create(t, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0.12, 0), TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	Debris:AddItem(t, 1.3)
end

local function levelUp(tier)
	local g = ensureGui()
	local info = Tiers.get(tier)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.3)
	frame.Size = UDim2.fromOffset(560, 150)
	frame.BackgroundColor3 = Palette.cream
	frame.BorderSizePixel = 0
	frame.Parent = g
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 28)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Palette.yellow
	stroke.Thickness = 6
	stroke.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = frame
	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.Font = Enum.Font.FredokaOne
	title.TextSize = 44
	title.TextColor3 = Palette.orange
	title.Text = "⭐ NIVEAU " .. tier .. " ! ⭐"
	title.Parent = frame
	local sub = Instance.new("TextLabel")
	sub.BackgroundTransparency = 1
	sub.Position = UDim2.fromScale(0, 0.5)
	sub.Size = UDim2.new(1, 0, 0.4, 0)
	sub.Font = Enum.Font.FredokaOne
	sub.TextSize = 30
	sub.TextColor3 = Palette.electric
	sub.Text = info.name
	sub.Parent = frame
	TweenService:Create(scale, TweenInfo.new(0.6, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(3.2, function()
		local tw = TweenService:Create(scale, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
		tw:Play()
		tw.Completed:Wait()
		frame:Destroy()
	end)

	-- Confettis autour du joueur
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local base = root and root.Position or Workspace.CurrentCamera.CFrame.Position + Workspace.CurrentCamera.CFrame.LookVector * 30
	for i = 1, 6 do
		task.delay(i * 0.18, function()
			burst(base + Vector3.new(math.random(-12, 12), 14 + math.random(0, 8), math.random(-12, 12)), RAINBOW, 60, 38, 1.4)
		end)
	end
end

--------------------------------------------------------------------------------
-- Démarrage
--------------------------------------------------------------------------------
function Effects.start()
	Store.changed:connect(function(kind)
		if kind == "state" then
			watchPlot()
			local st = Store.state
			if st then
				if lastTier and st.tier > lastTier then
					levelUp(st.tier)
				end
				lastTier = st.tier
			end
		elseif kind == "sim" then
			local sim = Store.sim
			if not sim then
				return
			end
			-- Achat : l'argent baisse plus vite que les dépenses courantes
			if lastMoney and Store.ctx and Store.ctx.own then
				local drop = lastMoney - sim.money
				if drop > sim.exp.total / Config.GAME_HOUR + 1 then
					spendPopup(drop)
				end
			end
			lastMoney = sim.money
			-- Revenus : "+$" au-dessus d'un rack toutes les 3 secondes
			if os.clock() - lastIncomePopup >= 3 and sim.revenueH > 0 then
				lastIncomePopup = os.clock()
				local rack = pickRack()
				if rack and rack.PrimaryPart then
					floatingText(rack.PrimaryPart.Position + Vector3.new(0, 14, 0), "+" .. Util.formatMoney(sim.revenueH / 20), Palette.mint)
				end
			end
		end
	end)
end

return Effects
