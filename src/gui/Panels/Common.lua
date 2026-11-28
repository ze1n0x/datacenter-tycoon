--[[
	Common : helpers partagés par les panneaux (cartes d'article, raisons de blocage, formats).
]]

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalog = require(Shared.Catalog)
local Research = require(Shared.Research)
local Util = require(Shared.Util)
local Tiers = require(Shared.Tiers)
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

-- Carte d'article avec bouton d'action. opts = { action, onAction, style, disabledReason }
function Common.itemCard(parent, item, opts)
	opts = opts or {}
	local lock = Common.lockReason(item)
	local card = UI.card(parent, { gap = 4 })
	local head = UI.frame(card, { size = UDim2.new(1, 0, 0, 24), color = T.surface2 })
	head.BackgroundTransparency = 1
	UI.text(head, item.name, { bold = true, size = 13, h = 24, width = UDim2.new(1, -150, 0, 24), wrap = false })
	local priceText = Util.formatMoney(item.price) .. (item.perCell and " / case" or "")
	UI.text(head, priceText, { bold = true, size = 13, color = T.accent, h = 24, width = UDim2.new(0, 140, 0, 24), position = UDim2.new(1, -140, 0, 0), align = Enum.TextXAlignment.Right, wrap = false })
	UI.text(card, Common.statsText(item), { size = 11, color = T.muted })
	if item.desc then
		UI.text(card, item.desc, { size = 11, color = Color3.fromRGB(170, 180, 194) })
	end
	if opts.action then
		local row = UI.hstack(card, { h = 28, gap = 8 })
		local disabled = lock ~= nil or opts.disabled
		UI.button(row, opts.action, opts.onAction, { style = opts.style or "primary", disabled = disabled })
		if lock then
			UI.text(row, lock, { size = 11, color = T.warn, h = 28, width = UDim2.new(0, 220, 0, 28), wrap = false })
		elseif opts.note then
			UI.text(row, opts.note, { size = 11, color = T.muted, h = 28, width = UDim2.new(0, 220, 0, 28), wrap = false })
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
