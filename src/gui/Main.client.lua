--[[
	Interface principale : barre de supervision (tableau de bord), navigation, panneaux, toasts, aide à la construction.
	Les panneaux (Panels/*) exposent render(body, ctx) ; ctx.live(fn) enregistre une mise à jour à 1 Hz.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Cosmetics = require(Shared.Cosmetics)
local Tiers = require(Shared.Tiers)
local Store = require(Shared.ClientCore.Store)

local UI = require(script.Parent.UI)
local T = UI.theme

local gui = script.Parent
local viewport = (Workspace.CurrentCamera or Workspace:WaitForChild("Camera")).ViewportSize
local compact = viewport.X < 1000

local root = UI.frame(gui, { size = UDim2.fromScale(1, 1), color = T.bg })
root.BackgroundTransparency = 1
root.Name = "Root"

--------------------------------------------------------------------------------
-- Barre supérieure : indicateurs clés (live)
--------------------------------------------------------------------------------
local top = UI.frame(root, { size = UDim2.new(1, 0, 0, 56), color = T.surface })
top.Name = "TopBar"
local topLayout = UI.listLayout(top, 0, true)
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
UI.pad(top, 12, 0, 12, 2)
-- Filet d'accent sous la barre (hors du layout de la barre)
local topLine = UI.frame(root, { size = UDim2.new(1, 0, 0, 2), position = UDim2.new(0, 0, 0, 54), color = T.accent })
UI.accent(topLine, "BackgroundColor3")

local live = {} -- clé -> { value = TextLabel, sub = TextLabel?, bar = ? }

local function kpi(key, title, width)
	local f = UI.frame(top, { size = UDim2.new(0, width, 1, 0), color = T.surface })
	f.BackgroundTransparency = 1
	UI.text(f, title, { size = 10, bold = true, color = T.muted, h = 14, position = UDim2.new(0, 0, 0, 7), width = UDim2.new(1, -8, 0, 14), wrap = false })
	local v = UI.text(f, "--", { size = 17, bold = true, h = 22, position = UDim2.new(0, 0, 0, 20), width = UDim2.new(1, -8, 0, 22), wrap = false })
	local sub = UI.text(f, "", { size = 11, color = T.muted, h = 12, position = UDim2.new(0, 0, 0, 40), width = UDim2.new(1, -8, 0, 12), wrap = false })
	live[key] = { value = v, sub = sub }
end

-- Largeur des indicateurs adaptée à l'écran (la barre ne déborde plus)
local ctxWidth = compact and 0 or 220
local wide = math.clamp(math.floor((viewport.X - 24 - 150 - ctxWidth + 26) / 7), 78, 136)
kpi("money", "ARGENT", wide + 14)
kpi("income", "REVENUS / H", wide)
kpi("power", "ÉLECTRICITÉ", wide)
kpi("temp", "TEMPÉRATURE", wide - 20)
kpi("servers", "SERVEURS", wide - 20)
kpi("compute", "CALCUL", wide)
kpi("bw", "BANDE PASSANTE", wide)

local statusPill = UI.frame(top, { size = UDim2.new(0, 150, 0, 34), color = T.surface3, round = true })
local statusLabel = UI.text(statusPill, "SYSTÈME", { size = 12, bold = true, h = 34, align = Enum.TextXAlignment.Center })
live.status = { value = statusLabel, pill = statusPill }

-- Qui consulte-t-on ? (propriétaire / visite)
local ctxLabel = UI.text(top, "", { size = 11, color = T.muted, h = 40, width = UDim2.new(0, ctxWidth, 1, 0), align = Enum.TextXAlignment.Right })

--------------------------------------------------------------------------------
-- Panneaux
--------------------------------------------------------------------------------
local panelDefs = {
	{ id = "dashboard", label = "Tableau de bord", module = "Dashboard" },
	{ id = "build", label = "Construction", module = "Build" },
	{ id = "hardware", label = "Matériel", module = "Hardware" },
	{ id = "network", label = "Réseau", module = "Network" },
	{ id = "research", label = "Recherche", module = "Research" },
	{ id = "employees", label = "Employés", module = "Employees" },
	{ id = "finance", label = "Finances", module = "Finance" },
	{ id = "business", label = "Services & contrats", module = "Business" },
	{ id = "stats", label = "Statistiques", module = "Stats" },
	{ id = "social", label = "Social & classements", module = "Social" },
	{ id = "shop", label = "Boutique cosmétique", module = "Shop" },
}

local modules = {}
for _, d in ipairs(panelDefs) do
	local ok, m = pcall(function()
		return require(script.Parent.Panels[d.module])
	end)
	if ok then
		modules[d.id] = m
	else
		warn("[UI] panneau " .. d.module .. " : " .. tostring(m))
	end
end

local panelWidth = compact and math.floor(viewport.X * 0.62) or 640
local nav = UI.frame(root, { size = UDim2.new(0, 168, 1, -64), position = UDim2.new(0, 0, 0, 56), color = T.surface })
nav.Name = "Nav"
UI.pad(nav, 8, 10, 8, 8)
UI.listLayout(nav, 4)

nav.Active = true -- les clics sur l'interface ne doivent pas traverser vers le monde (construction)
top.Active = true
local panelFrame = UI.frame(root, { size = UDim2.new(0, panelWidth, 1, -128), position = UDim2.new(0, 176, 0, 64), color = T.surface, round = true, stroke = true })
panelFrame.Name = "Panel"
panelFrame.Visible = false
panelFrame.Active = true
local panelTitle = UI.text(panelFrame, "", { size = 15, bold = true, h = 40, position = UDim2.new(0, 14, 0, 0), width = UDim2.new(1, -60, 0, 40) })
UI.button(panelFrame, "✕", function()
	panelFrame.Visible = false
end, { size = UDim2.new(0, 28, 0, 28), position = UDim2.new(1, -36, 0, 6) })
local body = UI.scroll(panelFrame, { size = UDim2.new(1, -16, 1, -52), position = UDim2.new(0, 8, 0, 44), gap = 8 })

local current
local liveCallbacks = {}
local navButtons = {}
local rendering = false

local function renderPanel()
	if not current or not modules[current] or not Store.state then
		return
	end
	local scrollPos = body.CanvasPosition
	for _, c in ipairs(body:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then
			c:Destroy()
		end
	end
	liveCallbacks = {}
	local ctx = {
		live = function(fn)
			table.insert(liveCallbacks, fn)
			if Store.sim then
				fn(Store.sim)
			end
		end,
		close = function()
			panelFrame.Visible = false
		end,
		open = nil,
	}
	local ok, err = pcall(modules[current].render, body, ctx)
	if not ok then
		warn("[UI] " .. current .. " : " .. tostring(err))
		UI.text(body, "Erreur d'affichage de ce panneau.", { color = T.error })
	end
	task.defer(function()
		body.CanvasPosition = scrollPos
	end)
end

local function setNavActive()
	for id, b in pairs(navButtons) do
		local active = (id == current) and panelFrame.Visible
		b.BackgroundColor3 = active and T.surface3 or T.surface
		b.TextColor3 = active and T.accent or T.text
	end
end

local function openPanel(id, force)
	if current == id and panelFrame.Visible and not force then
		panelFrame.Visible = false
		setNavActive()
		return
	end
	current = id
	for _, d in ipairs(panelDefs) do
		if d.id == id then
			panelTitle.Text = d.label
		end
	end
	panelFrame.Visible = true
	body.CanvasPosition = Vector2.new()
	renderPanel()
	setNavActive()
end

for _, d in ipairs(panelDefs) do
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Size = UDim2.new(1, 0, 0, 34)
	b.BackgroundColor3 = T.surface
	b.BorderSizePixel = 0
	b.Text = "  " .. d.label
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.Font = T.fontBold
	b.TextSize = 12
	b.TextColor3 = T.text
	UI.corner(b)
	b.Parent = nav
	b.MouseButton1Click:Connect(function()
		openPanel(d.id)
	end)
	b.MouseEnter:Connect(function()
		if current ~= d.id or not panelFrame.Visible then
			b.BackgroundColor3 = T.surface2
		end
	end)
	b.MouseLeave:Connect(setNavActive)
	navButtons[d.id] = b
end
UI.text(nav, "Tab : vue aérienne", { size = 11, color = T.muted, h = 16, order = 99 })
UI.text(nav, "R : pivoter · X : annuler", { size = 11, color = T.muted, h = 16, order = 100 })

-- Ouvre un panneau depuis un autre module
_G.DCTOpenPanel = openPanel

--------------------------------------------------------------------------------
-- Barre d'aide à la construction (bas d'écran)
--------------------------------------------------------------------------------
local hint = UI.frame(root, { size = UDim2.new(0, 520, 0, 40), position = UDim2.new(0.5, 90, 1, -52), anchor = Vector2.new(0.5, 0), color = T.surface, round = true, stroke = true })
hint.Visible = false
hint.Active = true
local hintText = UI.text(hint, "", { size = 12, h = 40, position = UDim2.new(0, 14, 0, 0), width = UDim2.new(1, -110, 1, 0) })
UI.button(hint, "Terminer", function()
	Store.setBuild(nil)
end, { size = UDim2.new(0, 84, 0, 28), position = UDim2.new(1, -92, 0, 6), style = "primary" })

local Catalog = require(Shared.Catalog)
local function updateHint()
	local b = Store.build
	hint.Visible = b ~= nil
	if not b then
		return
	end
	if b.kind == "place" then
		local def = Catalog.get(b.item)
		hintText.Text = string.format("Pose : %s (%s) — clic gauche pour poser · R pivoter · X annuler", def.name, Util.formatMoney(def.price))
	elseif b.kind == "move" then
		hintText.Text = "Déplacer : cliquez un équipement puis sa nouvelle position · R pivoter"
	elseif b.kind == "delete" then
		hintText.Text = "Vendre : cliquez un équipement pour le revendre (55% de sa valeur)"
	elseif b.kind == "link" then
		hintText.Text = "Câbler (" .. Catalog.get(b.cable).name .. ") : cliquez la source (rack/switch) puis la cible (switch/routeur)"
	else
		hintText.Text = "Inspection : cliquez un rack pour voir son contenu"
	end
end

--------------------------------------------------------------------------------
-- Toasts
--------------------------------------------------------------------------------
local toastHost = UI.frame(root, { size = UDim2.new(0, 380, 0, 300), position = UDim2.new(0.5, 90, 0, 64), anchor = Vector2.new(0.5, 0), color = T.bg })
toastHost.BackgroundTransparency = 1
local tl = UI.listLayout(toastHost, 6)
tl.HorizontalAlignment = Enum.HorizontalAlignment.Center

Store.toasts:connect(function(text, kind)
	local color = UI.statusColor(kind == "info" and "x" or kind)
	if kind == "info" then
		color = T.accent
	end
	local f = UI.frame(toastHost, { size = UDim2.new(1, 0, 0, 0), color = T.surface2, round = true, stroke = true, auto = true })
	f.BackgroundTransparency = 1
	local sk = f:FindFirstChildOfClass("UIStroke")
	if sk then
		sk.Color = color
	end
	local lbl = UI.text(f, text, { size = 12, width = UDim2.new(1, -20, 0, 0) })
	lbl.Position = UDim2.new(0, 14, 0, 0)
	UI.pad(f, 0, 8, 0, 8)
	TweenService:Create(f, TweenInfo.new(0.2), { BackgroundTransparency = 0 }):Play()
	task.delay(4.5, function()
		local tw = TweenService:Create(f, TweenInfo.new(0.3), { BackgroundTransparency = 1 })
		tw:Play()
		tw.Completed:Wait()
		f:Destroy()
	end)
end)

--------------------------------------------------------------------------------
-- Mise à jour live de la barre supérieure
--------------------------------------------------------------------------------
local function updateTop(sim)
	local st = Store.state
	if not sim or not st then
		return
	end
	local L = live
	L.money.value.Text = Util.formatMoney(sim.money)
	L.money.value.TextColor3 = sim.money < 0 and T.error or T.text
	L.money.sub.Text = Tiers.get(st.tier).short .. " · Rép. " .. math.floor(sim.rep)
	L.income.value.Text = Util.formatMoney(sim.revenueH)
	L.income.value.TextColor3 = sim.netH >= 0 and T.ok or T.error
	L.income.sub.Text = "net " .. (sim.netH >= 0 and "+" or "") .. Util.formatMoney(sim.netH) .. "/h"
	L.power.value.Text = Util.formatPower(sim.power.demandW)
	L.power.value.TextColor3 = sim.power.factor < 1 and T.error or T.text
	L.power.sub.Text = "capacité " .. Util.formatPower(sim.power.supplyW)
	L.temp.value.Text = Util.formatTemp(sim.maxTemp)
	L.temp.value.TextColor3 = sim.maxTemp >= 45 and T.error or (sim.maxTemp >= 35 and T.warn or T.text)
	L.temp.sub.Text = "moy. " .. Util.formatTemp(sim.avgTemp)
	L.servers.value.Text = sim.servers.online .. " / " .. sim.servers.total
	L.servers.value.TextColor3 = sim.servers.failed > 0 and T.warn or T.text
	L.servers.sub.Text = sim.servers.failed > 0 and (sim.servers.failed .. " en panne") or "en ligne"
	L.compute.value.Text = Util.formatNumber(sim.computeScore) .. " CU"
	L.compute.sub.Text = "charge " .. math.floor(sim.util * 100) .. "%"
	L.bw.value.Text = Util.formatBandwidth(sim.cap.bw)
	L.bw.sub.Text = "latence " .. math.floor(sim.latency) .. " ms"
	local kind = sim.overall
	local label = kind == "error" and "CRITIQUE" or (kind == "warn" and "ATTENTION" or "NOMINAL")
	L.status.value.Text = label
	local c = UI.statusColor(kind)
	L.status.value.TextColor3 = c
	L.status.pill.BackgroundColor3 = c
	L.status.pill.BackgroundTransparency = 0.82
end

local function updateCtx()
	local c = Store.ctx
	if not c then
		return
	end
	local roles = { "Visiteur", "Opérateur", "Gestionnaire", "Propriétaire" }
	ctxLabel.Text = (c.own and "Votre datacenter" or ("Datacenter de " .. c.ownerName)) .. "\n" .. roles[c.role]
end

local lastTheme
local function applyTheme()
	local st = Store.state
	if not st then
		return
	end
	local id = st.cosmetics.equipped.theme
	if id ~= lastTheme then
		lastTheme = id
		local c = Cosmetics.get(id)
		if c and c.accent then
			UI.setAccent(c.accent)
		end
	end
end

local pendingRender = false
Store.changed:connect(function(kind)
	if kind == "sim" then
		updateTop(Store.sim)
		for _, fn in ipairs(liveCallbacks) do
			pcall(fn, Store.sim)
		end
	elseif kind == "state" then
		applyTheme()
		updateCtx()
		if not pendingRender then
			pendingRender = true
			task.defer(function()
				pendingRender = false
				if panelFrame.Visible then
					renderPanel()
				end
			end)
		end
		updateTop(Store.sim)
		if not current then
			openPanel("dashboard")
		end
	elseif kind == "build" then
		updateHint()
	elseif kind == "select" then
		openPanel("hardware", true)
	elseif kind == "lb" then
		if panelFrame.Visible and (current == "social" or current == "stats") then
			renderPanel()
		end
	end
end)

-- Si l'état est déjà arrivé avant le démarrage de cette interface, on l'affiche tout de suite
if Store.state then
	applyTheme()
	updateCtx()
	updateTop(Store.sim)
	if not current then
		openPanel("dashboard")
	end
end
