--[[
	Social : visites, gestion coopérative (rôles), visibilité, classements mondiaux.
]]

local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Util = require(Shared.Util)
local Store = require(Shared.ClientCore.Store)
local Net = require(Shared.ClientCore.Net)

local UI = require(script.Parent.Parent.UI)
local T = UI.theme

local Panel = {}

local lbBoard = "netWorth"
local cache = { list = nil, lb = nil, at = -100, fetching = false }
local BOARDS = {
	{ "netWorth", "Valeur nette" },
	{ "compute", "Puissance" },
	{ "earned", "Revenus cumulés" },
}
local ROLE_LABEL = { viewer = "Lecteur", operator = "Opérateur", manager = "Gestionnaire" }

function Panel.render(body, ctx)
	local st = Store.state
	local ctxInfo = Store.ctx
	local own = ctxInfo.own

	-- Visites
	UI.section(body, "Datacenters sur ce serveur")
	if not own then
		UI.button(body, "← Retourner dans mon datacenter", function()
			Net.act("social.home")
		end, { style = "primary" })
	end
	-- Rafraîchissement asynchrone (ne jamais bloquer le rendu d'un panneau)
	if os.clock() - cache.at > 4 and not cache.fetching then
		cache.fetching = true
		task.spawn(function()
			local ok, list = Net.request("social.list")
			local ok2, lb = Net.request("lb.get")
			cache.list = ok and list or cache.list
			cache.lb = ok2 and lb or cache.lb
			cache.at = os.clock()
			cache.fetching = false
			Store.changed:fire("lb")
		end)
	end
	if cache.list then
		for _, e in ipairs(cache.list) do
			local c = UI.card(body, { gap = 4 })
			local head = UI.frame(c, { size = UDim2.new(1, 0, 0, 24), color = T.surface2 })
			head.BackgroundTransparency = 1
			UI.text(head, e.name .. (e.ownerId == Players.LocalPlayer.UserId and " (vous)" or ""), { bold = true, size = 13, h = 24, width = UDim2.new(0.6, 0, 1, 0), wrap = false })
			if e.ownerId ~= ctxInfo.ownerId then
				UI.button(head, e.visitable and "Visiter" or "Privé", function()
					Net.act("social.visit", { ownerId = e.ownerId })
				end, { size = UDim2.new(0, 80, 0, 24), position = UDim2.new(1, -80, 0, 0), disabled = not e.visitable, style = "primary" })
			else
				UI.pill(head, "ICI", T.accent).Position = UDim2.new(1, -50, 0, 2)
			end
			UI.text(c, string.format("Niveau %d · réputation %d · valeur %s · votre rôle : %s", e.tier, math.floor(e.rep), Util.formatMoney(e.netWorth), e.role), { size = 11, color = T.muted })
		end
	end

	-- Coopération (propriétaire)
	UI.section(body, "Gestion coopérative")
	if not own then
		UI.text(body, "Seul le propriétaire gère les permissions. Votre rôle ici : " .. ({ "Visiteur", "Opérateur", "Gestionnaire", "Propriétaire" })[Store.role()], { size = 12, color = T.muted })
	else
		UI.text(body, "Invitez des joueurs présents sur ce serveur à gérer votre datacenter avec un rôle : Lecteur (voir), Opérateur (construire/matériel), Gestionnaire (finances, recherche, employés). Les actions sont validées par le serveur.", { size = 11, color = T.muted })
		local toggle = UI.card(body)
		UI.text(toggle, "Visites publiques : " .. (st.settings.publicVisits and "autorisées" or "refusées"), { bold = true, size = 12, h = 18 })
		UI.button(toggle, st.settings.publicVisits and "Rendre privé" or "Autoriser les visites", function()
			Net.act("settings.set", { key = "publicVisits", value = not st.settings.publicVisits })
		end)
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= Players.LocalPlayer then
				local role = st.coop[tostring(p.UserId)]
				local c = UI.card(body, { gap = 4 })
				UI.text(c, p.DisplayName .. "  —  " .. (role and ROLE_LABEL[role] or "aucun rôle"), { bold = true, size = 12, h = 18 })
				local row = UI.hstack(c, { h = 26, gap = 4 })
				for _, r in ipairs({ "viewer", "operator", "manager" }) do
					UI.button(row, ROLE_LABEL[r], function()
						Net.act("coop.set", { userId = p.UserId, role = r }, "Rôle attribué")
					end, { style = role == r and "primary" or "ghost", h = 24 })
				end
				if role then
					UI.button(row, "Retirer", function()
						Net.act("coop.remove", { userId = p.UserId })
					end, { style = "danger", h = 24 })
				end
			end
		end
		if next(st.coop) == nil then
			UI.text(body, "Aucun coopérant pour l'instant.", { size = 11, color = T.muted })
		end
	end

	-- Classements
	UI.section(body, "Classements mondiaux")
	local row = UI.hstack(body, { h = 30, gap = 4 })
	for _, b in ipairs(BOARDS) do
		UI.button(row, b[2], function()
			lbBoard = b[1]
			Store.changed:fire("lb")
		end, { style = lbBoard == b[1] and "primary" or "ghost" })
	end
	local data = (Store.leaderboard or cache.lb or {})[lbBoard]
	if not data or #data == 0 then
		UI.text(body, "Classement en cours de chargement…", { size = 12, color = T.muted })
	else
		local card = UI.card(body, { gap = 2 })
		for _, e in ipairs(data) do
			local r = UI.frame(card, { size = UDim2.new(1, 0, 0, 22), color = T.surface2 })
			r.BackgroundTransparency = 1
			local mine = e.userId == Players.LocalPlayer.UserId
			UI.text(r, string.format("#%d  %s", e.rank, e.name), { size = 12, bold = mine, color = mine and T.accent or T.text, h = 22, width = UDim2.new(0.65, 0, 1, 0), wrap = false })
			local v = lbBoard == "compute" and (Util.formatNumber(e.value) .. " CU") or Util.formatMoney(e.value)
			UI.text(r, v, { size = 12, h = 22, width = UDim2.new(0.35, 0, 1, 0), position = UDim2.new(0.65, 0, 0, 0), align = Enum.TextXAlignment.Right, wrap = false })
		end
	end
end

return Panel
