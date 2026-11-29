--[[
	Common : helpers partagés par les panneaux (cartes d'article, raisons de blocage, formats).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Research = require(Shared.Research)
local Util = require(Shared.Util)
local Tiers = require(Shared.Tiers)
local Palette = require(Shared.Palette)
local ModelFactory = require(Shared.ModelFactory)
local Store = require(Shared.ClientCore.Store)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Common = {}

-- Raison pour laquelle un article n'est pas disponible (nil = disponible)
function Common.lockReason(item)
	local st = Store.state
	if st.tier < item.tier then
		return "Niveau requis : " .. Tiers.get(item.tier).short
	end
	if item.req and not st.research.done[item.req] then
		local r = Research.get(item.req)
		return "Recherche requise : " .. (r and r.name or item.req)
	end
	return nil
end

local function rel(item)
	return string.format("fiabilité %.1f%%", item.rel * 100)
end

-- Description technique d'un article
function Common.statsText(it)
	local parts = {}
	local function add(s)
		table.insert(parts, s)
	end
	local c = it.cat
	if c == "cpu" then
		add(string.format("%d CU · %d coeurs · gén. %d", it.compute, it.cores, it.gen))
	elseif c == "gpu" then
		add(string.format("%d GU · %d Go VRAM", it.compute, it.vram))
	elseif c == "ram" then
		add(string.format("%d Go · perf x%.2f", it.gb, it.perf))
	elseif c == "storage" then
		add(string.format("%s %s To · IOPS %d", string.upper(it.kind), tostring(it.tb), it.iops))
	elseif c == "server" then
		add(string.format("%dU · %d CPU · %d RAM · %d GPU · %d disques · %s", it.u, it.sockets, it.ramSlots, it.gpuSlots, it.bays, Util.formatBandwidth(it.nic)))
	elseif c == "rack" then
		add(string.format("%dU · max %s", it.u, Util.formatPower(it.maxW)))
	elseif c == "cabinet" then
		add(string.format("%d kW · portée %d cases · %d ports", it.capKW, it.range, it.ports))
	elseif c == "generator" then
		add(string.format("+%s", Util.formatPower(it.genKW * 1000)))
	elseif c == "cooling" then
		add(string.format("%d kW évacués · rendement %.1f", it.coolKW, it.cop))
	elseif c == "router" then
		add(string.format("uplink %s · %d ports · %.1f ms", Util.formatBandwidth(it.uplink), it.ports, it.lat))
	elseif c == "switch" then
		add(string.format("%d ports · fond de panier %s · %.2f ms", it.ports, Util.formatBandwidth(it.bw), it.lat))
	elseif c == "cable" then
		add(string.format("%s · %.2f ms · %s", Util.formatBandwidth(it.speed), it.lat, it.medium))
	end
	if it.watts and it.watts > 0 then
		add(Util.formatPower(it.watts) .. " conso")
	end
	if it.heat and it.heat > 0 and it.cat ~= "cpu" and it.cat ~= "gpu" and it.cat ~= "ram" and it.cat ~= "storage" and it.cat ~= "server" then
		add(Util.formatPower(it.heat) .. " chaleur")
	elseif it.heat and it.heat > 0 then
		add(Util.formatPower(it.heat) .. " chaleur")
	end
	if it.cat ~= "cable" then
		add(rel(it))
	end
	return table.concat(parts, "  ·  ")
end

-- Vignettes illustrées : modèle 3D réel (ViewportFrame) pour les équipements, icône colorée pour les composants
local ICONS = { cpu = "🧠", gpu = "🎮", ram = "🧩", storage = "💾", server = "🖥️", cable = "🔌" }
local templates = {}

local function categoryColor(item)
	if item.cat == "server" then
		return Palette.family[item.family] or Palette.mint
	end
	return Palette.category[item.cat] or (item.cat == "cpu" and Palette.violet) or (item.cat == "gpu" and Palette.coral) or (item.cat == "ram" and Palette.turquoise) or (item.cat == "storage" and Palette.orange) or (item.cat == "cable" and Palette.sky) or Palette.sky
end

local function thumbnail(parent, item)
	local color = categoryColor(item)
	local box = UI.frame(parent, { size = UDim2.fromOffset(72, 72), color = color:Lerp(Color3.new(1, 1, 1), 0.6), round = 16, stroke = color })
	if Palette.category[item.cat] then
		local tpl = templates[item.id]
		if not tpl then
			tpl = ModelFactory.build(item.id, {})
			ModelFactory.strip(tpl)
			templates[item.id] = tpl
		end
		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromScale(1, 1)
		vp.BackgroundTransparency = 1
		vp.Ambient = Color3.fromRGB(200, 200, 205)
		vp.LightColor = Color3.new(1, 1, 1)
		vp.Parent = box
		local model = tpl:Clone()
		model.Parent = vp
		local cam = Instance.new("Camera")
		cam.FieldOfView = 40
		cam.Parent = vp
		vp.CurrentCamera = cam
		local cf, size = model:GetBoundingBox()
		local dist = math.max(size.X, size.Y, size.Z) * 1.9 + 2
		cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(0.55, 0.4, -1).Unit * dist, cf.Position)
	else
		UI.text(box, ICONS[item.cat] or "📦", { size = 34, h = 72, align = Enum.TextXAlignment.Center, wrap = false })
	end
	return box
end

-- Carte d'article avec bouton d'action. opts = { action, onAction, style, disabled, note }
function Common.itemCard(parent, item, opts)
	opts = opts or {}
	local lock = Common.lockReason(item)
	local card = UI.card(parent, { gap = 6 })
	local row = UI.frame(card, { size = UDim2.new(1, 0, 0, 0), auto = true, color = T.card })
	row.BackgroundTransparency = 1
	local icon = thumbnail(row, item)
	icon.Position = UDim2.new(0, 0, 0, 0)
	local col = UI.vstack(row, { gap = 3 })
	col.Position = UDim2.new(0, 82, 0, 0)
	col.Size = UDim2.new(1, -82, 0, 0)
	local minH = Instance.new("UISizeConstraint")
	minH.MinSize = Vector2.new(0, 72)
	minH.Parent = col
	local head = UI.frame(col, { size = UDim2.new(1, 0, 0, 24), color = T.card })
	head.BackgroundTransparency = 1
	UI.text(head, item.name, { bold = true, size = 14, h = 24, width = UDim2.new(1, -130, 0, 24), wrap = false })
	local priceText = Util.formatMoney(item.price) .. (item.perCell and " / case" or "")
	UI.text(head, priceText, { bold = true, size = 14, color = T.accent, h = 24, width = UDim2.new(0, 130, 0, 24), position = UDim2.new(1, -130, 0, 0), align = Enum.TextXAlignment.Right, wrap = false })
	UI.text(col, Common.statsText(item), { size = 11, color = T.muted })
	if item.desc then
		UI.text(col, item.desc, { size = 11, color = T.text })
	end
	if opts.action then
		local arow = UI.hstack(card, { h = 32, gap = 8 })
		local disabled = lock ~= nil or opts.disabled
		UI.button(arow, opts.action, opts.onAction, { style = opts.style or "primary", disabled = disabled })
		if lock then
			UI.text(arow, "🔒 " .. lock, { size = 11, color = T.warn, h = 30, width = UDim2.new(0, 260, 0, 30), wrap = false })
		elseif opts.note then
			UI.text(arow, opts.note, { size = 11, color = T.muted, h = 30, width = UDim2.new(0, 260, 0, 30), wrap = false })
		end
	end
	return card
end

function Common.title(parent, text, sub)
	UI.text(parent, text, { bold = true, size = 14, h = 22 })
	if sub then
		UI.text(parent, sub, { size = 11, color = T.muted })
	end
end

-- Liste les racks dans un ordre stable
function Common.sortedBuildings(filterCat)
	local list = {}
	for id, b in pairs(Store.state.buildings) do
		if not filterCat or Catalog.get(b.t).cat == filterCat then
			table.insert(list, b)
		end
	end
	table.sort(list, function(a, b)
		if a.room ~= b.room then
			return a.room < b.room
		end
		return tonumber(string.sub(a.id, 2)) < tonumber(string.sub(b.id, 2))
	end)
	return list
end

function Common.statusText(status)
	local m = { ok = "En ligne", idle = "Inactif", warn = "Alerte", failed = "En panne", offline = "Hors ligne" }
	return m[status] or status
end

function Common.statusColor(status)
	if status == "ok" then
		return T.ok
	elseif status == "idle" then
		return Color3.fromRGB(80, 160, 255)
	elseif status == "warn" then
		return T.warn
	elseif status == "failed" then
		return T.error
	end
	return T.muted
end

return Common
