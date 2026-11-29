--[[
	Interface principale CARTOON : barre d'indicateurs illustrés, menu coloré à icônes, fenêtres à ouverture "rebond",
	toasts à emojis, aide à la construction. Les panneaux (Panels/*) exposent render(body, ctx) ;
	ctx.live(fn) enregistre une mise à jour à 1 Hz.
]]

local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Cosmetics = require(Shared.Cosmetics)
local Tiers = require(Shared.Tiers)
local Palette = require(Shared.Palette)
local Catalog = require(Shared.Catalog)
local Store = require(Shared.ClientCore.Store)

local UI = require(script.Parent.UI)
local T = UI.theme

local gui = script.Parent
local viewport = (Workspace.CurrentCamera or Workspace:WaitForChild("Camera")).ViewportSize
local compact = viewport.X < 1000

local root = UI.frame(gui, { size = UDim2.fromScale(1, 1) })
root.BackgroundTransparency = 1
root.Name = "Root"

--------------------------------------------------------------------------------
-- Barre supérieure : indicateurs illustrés (en direct)
--------------------------------------------------------------------------------
local TOP_H = 76
local top = UI.frame(root, { size = UDim2.new(1, 0, 0, TOP_H), color = T.surface })
top.Name = "TopBar"
top.Active = true -- les clics sur l'interface ne traversent pas vers le monde (construction)
top.BackgroundTransparency = 0.04
local topLayout = UI.listLayout(top, 6, true)
topLayout.VerticalAlignment = Enum.VerticalAlignment.Center
UI.pad(top, 10, 0, 10, 4)
-- Liseré d'accent sous la barre (hors du layout)
local topLine = UI.frame(root, { size = UDim2.new(1, 0, 0, 5), position = UDim2.new(0, 0, 0, TOP_H - 5), color = T.accent, round = false })
UI.accent(topLine, "BackgroundColor3")

local live = {}

local function chip(key, icon, title, width, color)
	local f = UI.frame(top, { size = UDim2.new(0, width, 0, 62), color = T.card, round = 16, stroke = color })
	local ic = UI.text(f, icon, { size = 22, h = 62, width = UDim2.new(0, 34, 1, 0), position = UDim2.new(0, 6, 0, 0), align = Enum.TextXAlignment.Center, wrap = false })
	UI.text(f, title, { size = 9, bold = true, color = T.muted, h = 14, position = UDim2.new(0, 40, 0, 5), width = UDim2.new(1, -44, 0, 14), wrap = false })
	local v = UI.text(f, "--", { size = 17, bold = true, h = 24, position = UDim2.new(0, 40, 0, 18), width = UDim2.new(1, -44, 0, 24), wrap = false })
	local sub = UI.text(f, "", { size = 10, color = T.muted, h = 14, position = UDim2.new(0, 40, 0, 42), width = UDim2.new(1, -44, 0, 14), wrap = false })
	live[key] = { value = v, sub = sub, icon = ic }
end

local statusW = 132
local ctxWidth = compact and 0 or 190
local cw = math.clamp(math.floor((viewport.X - 20 - statusW - ctxWidth - 6 * 9) / 7), 88, 156)
chip("money", "💰", "ARGENT", cw + 12, Palette.yellow)
chip("income", "📈", "REVENUS / H", cw, Palette.mint)
chip("power", "⚡", "ÉLECTRICITÉ", cw, Palette.orange)
chip("temp", "🌡️", "TEMPÉRATURE", cw - 12, Palette.coral)
chip("servers", "🖥️", "SERVEURS", cw - 12, Palette.electric)
chip("compute", "🧠", "CALCUL", cw, Palette.violet)
chip("bw", "🌐", "RÉSEAU", cw, Palette.turquoise)

local statusPill = UI.frame(top, { size = UDim2.new(0, statusW, 0, 62), color = T.card, round = 16, stroke = T.ok })
local statusEmoji = UI.text(statusPill, "😊", { size = 26, h = 62, width = UDim2.new(0, 40, 1, 0), position = UDim2.new(0, 6, 0, 0), align = Enum.TextXAlignment.Center, wrap = false })
local statusLabel = UI.text(statusPill, "TOUT VA BIEN", { size = 12, bold = true, h = 62, position = UDim2.new(0, 46, 0, 0), width = UDim2.new(1, -50, 1, 0) })
live.status = { value = statusLabel, emoji = statusEmoji, pill = statusPill }

local ctxLabel = UI.text(top, "", { size = 11, color = T.muted, h = 40, width = UDim2.new(0, ctxWidth, 1, 0), align = Enum.TextXAlignment.Right })

--------------------------------------------------------------------------------
-- Panneaux et menu
--------------------------------------------------------------------------------
local panelDefs = {
	{ id = "dashboard", label = "Tableau de bord", icon = "🏠", color = Palette.electric, module = "Dashboard" },
	{ id = "build", label = "Construction", icon = "🔨", color = Palette.orange, module = "Build" },
	{ id = "hardware", label = "Matériel", icon = "🖥️", color = Palette.mint, module = "Hardware" },
	{ id = "network", label = "Réseau", icon = "🌐", color = Palette.turquoise, module = "Network" },
	{ id = "research", label = "Recherche", icon = "🔬", color = Palette.violet, module = "Research" },
	{ id = "employees", label = "Employés", icon = "🧑‍🔧", color = Palette.coral, module = "Employees" },
	{ id = "finance", label = "Finances", icon = "💰", color = Palette.yellow, module = "Finance" },
	{ id = "business", label = "Services & contrats", icon = "📜", color = Palette.sky, module = "Business" },
	{ id = "stats", label = "Statistiques", icon = "📊", color = Palette.mint, module = "Stats" },
	{ id = "social", label = "Social & classements", icon = "🏆", color = Palette.orange, module = "Social" },
	{ id = "shop", label = "Boutique cosmétique", icon = "🎨", color = Palette.coral, module = "Shop" },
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

local navW = compact and 150 or 188
local nav = UI.scroll(root, { size = UDim2.new(0, navW, 1, -TOP_H - 10), position = UDim2.new(0, 8, 0, TOP_H + 6), gap = 6 })
nav.Name = "Nav"
nav.Active = true
nav.ScrollBarThickness = 0

local panelWidth = compact and math.floor(viewport.X * 0.62) or 660
local panelFrame = UI.frame(root, { size = UDim2.new(0, panelWidth, 1, -TOP_H - 22), position = UDim2.new(0, navW + 18, 0, TOP_H + 8), color = T.surface, round = 22 })
panelFrame.Name = "Panel"
panelFrame.Visible = false
panelFrame.Active = true
local panelStroke = UI.stroke(panelFrame, T.accent, 4)
local titleBar = UI.frame(panelFrame, { size = UDim2.new(1, 0, 0, 50), color = T.accent, round = 18 })
UI.accent(titleBar, "BackgroundColor3")
local panelTitle = UI.text(titleBar, "", { size = 18, bold = true, color = Color3.new(1, 1, 1), h = 50, position = UDim2.new(0, 16, 0, 0), width = UDim2.new(1, -70, 1, 0), wrap = false })
local body = UI.scroll(panelFrame, { size = UDim2.new(1, -20, 1, -64), position = UDim2.new(0, 10, 0, 58), gap = 10 })

local current
local liveCallbacks = {}
local navButtons = {}
local setNavActive

UI.button(titleBar, "✕", function()
	panelFrame.Visible = false
	setNavActive()
end, { size = UDim2.new(0, 34, 0, 34), position = UDim2.new(1, -42, 0, 8), style = "danger" })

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
			setNavActive()
		end,
	}
	local ok, err = pcall(modules[current].render, body, ctx)
	if not ok then
		warn("[UI] " .. current .. " : " .. tostring(err))
		UI.text(body, "😵 Oups, ce panneau a un souci d'affichage.", { color = T.error })
	end
	task.defer(function()
		body.CanvasPosition = scrollPos
	end)
end

function setNavActive()
	for id, entry in pairs(navButtons) do
		local active = (id == current) and panelFrame.Visible
		entry.button.BackgroundColor3 = active and entry.color:Lerp(Color3.new(1, 1, 1), 0.55) or Color3.new(1, 1, 1)
		entry.button.TextColor3 = T.text
		entry.stroke.Color = active and UI.shade(entry.color, 0.7) or entry.color
	end
end

local function openPanel(id, force)
	if current == id and panelFrame.Visible and not force then
		panelFrame.Visible = false
		setNavActive()
		return
	end
	local wasVisible = panelFrame.Visible
	current = id
	for _, d in ipairs(panelDefs) do
		if d.id == id then
			panelTitle.Text = d.icon .. "  " .. d.label
		end
	end
	panelFrame.Visible = true
	body.CanvasPosition = Vector2.new()
	renderPanel()
	setNavActive()
	if not wasVisible then
		UI.popOpen(panelFrame)
	end
end

for i, d in ipairs(panelDefs) do
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Size = UDim2.new(1, -4, 0, 40)
	b.BackgroundColor3 = Color3.new(1, 1, 1)
	b.BorderSizePixel = 0
	b.Text = d.icon .. "  " .. d.label
	b.TextXAlignment = Enum.TextXAlignment.Left
	b.Font = T.fontBold
	b.TextSize = 14
	b.TextColor3 = T.text
	b.LayoutOrder = i
	UI.pad(b, 12, 0, 6, 0)
	UI.corner(b, 14)
	local stroke = UI.stroke(b, d.color, 3)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	b.Parent = nav
	b.MouseButton1Click:Connect(function()
		openPanel(d.id)
	end)
	b.MouseEnter:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.12), { Scale = 1.05 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.15), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.07), { Scale = 0.94 }):Play()
	end)
	navButtons[d.id] = { button = b, color = d.color, stroke = stroke }
end
UI.text(nav, "⌨️ Tab : vue aérienne\nR : pivoter · X : annuler", { size = 11, color = T.muted, order = 99 })

-- Ouvre un panneau depuis un autre module
_G.DCTOpenPanel = openPanel

--------------------------------------------------------------------------------
-- Barre d'aide à la construction (bas d'écran)
--------------------------------------------------------------------------------
local hint = UI.frame(root, { size = UDim2.new(0, 560, 0, 48), position = UDim2.new(0.5, 90, 1, -62), anchor = Vector2.new(0.5, 0), color = Palette.yellow, round = 18, stroke = UI.shade(Palette.yellow, 0.7) })
hint.Visible = false
hint.Active = true
local hintText = UI.text(hint, "", { size = 12, bold = true, color = Palette.ink, h = 48, position = UDim2.new(0, 16, 0, 0), width = UDim2.new(1, -130, 1, 0) })
UI.button(hint, "Terminer ✔", function()
	Store.setBuild(nil)
end, { size = UDim2.new(0, 104, 0, 34), position = UDim2.new(1, -112, 0, 7), style = "primary" })

local function updateHint()
	local b = Store.build
	hint.Visible = b ~= nil
	if not b then
		return
	end
	if b.kind == "place" then
		local def = Catalog.get(b.item)
		hintText.Text = string.format("🏗️ Pose : %s (%s) — clic pour poser · R pivoter · X annuler", def.name, Util.formatMoney(def.price))
		UI.popOpen(hint)
	elseif b.kind == "move" then
		hintText.Text = "🚚 Déplacer : cliquez un équipement puis sa nouvelle place · R pivoter"
	elseif b.kind == "delete" then
		hintText.Text = "💸 Vendre : cliquez un équipement pour le revendre (55% de sa valeur)"
	elseif b.kind == "link" then
		hintText.Text = "🔌 Câbler (" .. Catalog.get(b.cable).name .. ") : cliquez la source puis la cible"
	else
		hintText.Text = "🔍 Inspection : cliquez un rack pour voir son contenu"
	end
end

--------------------------------------------------------------------------------
-- Toasts à emojis
--------------------------------------------------------------------------------
local toastHost = UI.frame(root, { size = UDim2.new(0, 420, 0, 320), position = UDim2.new(0.5, 90, 0, TOP_H + 10), anchor = Vector2.new(0.5, 0) })
toastHost.BackgroundTransparency = 1
local tl = UI.listLayout(toastHost, 8)
tl.HorizontalAlignment = Enum.HorizontalAlignment.Center

local TOAST_ICON = { ok = "✅", warn = "⚠️", error = "❌", info = "💡" }
local TOAST_COLOR = { ok = Palette.mint, warn = Palette.orange, error = Palette.coral, info = Palette.sky }

Store.toasts:connect(function(text, kind)
	local color = TOAST_COLOR[kind] or Palette.sky
	local f = UI.frame(toastHost, { size = UDim2.new(1, 0, 0, 0), color = Color3.new(1, 1, 1), round = 16, stroke = color, auto = true })
	local sk = f:FindFirstChildOfClass("UIStroke")
	if sk then
		sk.Thickness = 3.5
	end
	UI.text(f, (TOAST_ICON[kind] or "💡") .. "  " .. text, { size = 12, bold = true, width = UDim2.new(1, 0, 0, 0) })
	UI.pad(f, 12, 9, 12, 9)
	local sc = Instance.new("UIScale")
	sc.Scale = 0.6
	sc.Parent = f
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	task.delay(4.5, function()
		local tw = TweenService:Create(sc, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0 })
		tw:Play()
		tw.Completed:Wait()
		f:Destroy()
	end)
end)

--------------------------------------------------------------------------------
-- Mise à jour en direct de la barre supérieure
--------------------------------------------------------------------------------
local function updateTop(sim)
	local st = Store.state
	if not sim or not st then
		return
	end
	local L = live
	L.money.value.Text = Util.formatMoney(sim.money)
	L.money.value.TextColor3 = sim.money < 0 and T.error or T.text
	L.money.sub.Text = Tiers.get(st.tier).short .. " · ⭐ " .. math.floor(sim.rep)
	L.income.value.Text = Util.formatMoney(sim.revenueH)
	L.income.value.TextColor3 = sim.netH >= 0 and T.ok or T.error
	L.income.sub.Text = "net " .. (sim.netH >= 0 and "+" or "") .. Util.formatMoney(sim.netH) .. "/h"
	L.power.value.Text = Util.formatPower(sim.power.demandW)
	L.power.value.TextColor3 = sim.power.factor < 1 and T.error or T.text
	L.power.sub.Text = "max " .. Util.formatPower(sim.power.supplyW)
	L.temp.value.Text = Util.formatTemp(sim.maxTemp)
	L.temp.value.TextColor3 = sim.maxTemp >= 45 and T.error or (sim.maxTemp >= 35 and T.warn or T.text)
	L.temp.icon.Text = sim.maxTemp >= 45 and "🔥" or (sim.maxTemp >= 35 and "🥵" or "🌡️")
	L.temp.sub.Text = "moy. " .. Util.formatTemp(sim.avgTemp)
	L.servers.value.Text = sim.servers.online .. " / " .. sim.servers.total
	L.servers.value.TextColor3 = sim.servers.failed > 0 and T.warn or T.text
	L.servers.sub.Text = sim.servers.failed > 0 and (sim.servers.failed .. " en panne") or "en ligne"
	L.compute.value.Text = Util.formatNumber(sim.computeScore) .. " CU"
	L.compute.sub.Text = "charge " .. math.floor(sim.util * 100) .. "%"
	L.bw.value.Text = Util.formatBandwidth(sim.cap.bw)
	L.bw.sub.Text = "latence " .. math.floor(sim.latency) .. " ms"
	local kind = sim.overall
	L.status.value.Text = kind == "error" and "ALERTE !" or (kind == "warn" and "ATTENTION" or "TOUT VA BIEN")
	L.status.emoji.Text = kind == "error" and "🚨" or (kind == "warn" and "😟" or "😊")
	local c = UI.statusColor(kind)
	L.status.value.TextColor3 = c
	local stroke = L.status.pill:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = c
	end
end

local function updateCtx()
	local c = Store.ctx
	if not c then
		return
	end
	local roles = { "Visiteur", "Opérateur", "Gestionnaire", "Propriétaire" }
	ctxLabel.Text = (c.own and "🏡 Votre datacenter" or ("👋 Chez " .. c.ownerName)) .. "\n" .. roles[c.role]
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
			panelStroke.Color = c.accent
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
