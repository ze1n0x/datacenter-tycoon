--[[
	UI : boîte à outils d'interface CARTOON (thème clair et coloré, formes très arrondies, boutons "bonbon").
	  - palette : bleu ciel, bleu électrique, violet, turquoise, vert menthe, jaune, orange, blanc cassé
	  - polices : FredokaOne (titres, boutons, chiffres) + BuilderSans (texte courant)
	  - animations : survol (grossit), clic (s'enfonce), ouverture des fenêtres (rebond)
	Tous les composants sont créés par code : aucun asset externe.
]]

local TweenService = game:GetService("TweenService")

local Palette = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Palette)

local UI = {}

UI.theme = {
	bg = Palette.sky,
	surface = Palette.cream, -- fenêtres
	surface2 = Color3.fromRGB(238, 245, 255), -- cartes colorées légères
	surface3 = Color3.fromRGB(214, 228, 255), -- fonds de barres, boutons neutres
	card = Color3.fromRGB(255, 255, 255),
	border = Color3.fromRGB(187, 205, 245),
	text = Palette.ink,
	muted = Color3.fromRGB(105, 114, 165),
	accent = Palette.electric,
	ok = Color3.fromRGB(26, 186, 124),
	warn = Color3.fromRGB(240, 135, 20),
	error = Color3.fromRGB(240, 64, 98),
	violet = Palette.violet,
	turquoise = Palette.turquoise,
	yellow = Palette.yellow,
	mint = Palette.mint,
	coral = Palette.coral,
	orange = Palette.orange,
	font = Enum.Font.BuilderSansMedium,
	fontBold = Enum.Font.FredokaOne,
	radius = 12,
}
local T = UI.theme

local accentItems = {} -- { inst, prop }

function UI.accent(inst, prop)
	table.insert(accentItems, { inst, prop })
	inst[prop] = T.accent
end

function UI.setAccent(color)
	T.accent = color
	for i = #accentItems, 1, -1 do
		local it = accentItems[i]
		if not it[1]:IsDescendantOf(game) then
			table.remove(accentItems, i)
		else
			it[1][it[2]] = color
		end
	end
end

function UI.corner(inst, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or T.radius)
	c.Parent = inst
	return c
end

function UI.stroke(inst, color, thickness)
	local s = Instance.new("UIStroke")
	s.Color = color or T.border
	s.Thickness = thickness or 2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = inst
	return s
end

function UI.pad(inst, l, t, r, b)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, l or 0)
	p.PaddingTop = UDim.new(0, t or l or 0)
	p.PaddingRight = UDim.new(0, r or l or 0)
	p.PaddingBottom = UDim.new(0, b or t or l or 0)
	p.Parent = inst
	return p
end

function UI.listLayout(inst, padding, horizontal)
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, padding or 6)
	l.FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
	l.Parent = inst
	return l
end

local function shade(c, f)
	return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
end
UI.shade = shade

function UI.frame(parent, o)
	o = o or {}
	local f = Instance.new("Frame")
	f.BackgroundColor3 = o.color or T.surface
	f.BackgroundTransparency = o.transparency or 0
	f.BorderSizePixel = 0
	f.Size = o.size or UDim2.new(1, 0, 0, 40)
	if o.position then
		f.Position = o.position
	end
	if o.anchor then
		f.AnchorPoint = o.anchor
	end
	if o.auto then
		f.AutomaticSize = o.auto == true and Enum.AutomaticSize.Y or o.auto
	end
	if o.round ~= false and (o.round or o.stroke) then
		UI.corner(f, type(o.round) == "number" and o.round or nil)
	end
	if o.stroke then
		UI.stroke(f, type(o.stroke) == "userdata" and o.stroke or nil)
	end
	if o.clip then
		f.ClipsDescendants = true
	end
	f.LayoutOrder = o.order or 0
	f.Parent = parent
	return f
end

-- Conteneur vertical qui s'ajuste à son contenu
function UI.vstack(parent, o)
	o = o or {}
	local f = UI.frame(parent, { color = o.color, transparency = o.color and 0 or 1, size = o.size or UDim2.new(1, 0, 0, 0), auto = true, round = o.round, stroke = o.stroke, order = o.order })
	if o.color == nil then
		f.BackgroundTransparency = 1
	end
	UI.listLayout(f, o.gap or 6)
	if o.pad then
		UI.pad(f, o.pad, o.pad, o.pad, o.pad)
	end
	return f
end

function UI.hstack(parent, o)
	o = o or {}
	local f = UI.frame(parent, { color = o.color, size = o.size or UDim2.new(1, 0, 0, o.h or 28), round = o.round, stroke = o.stroke, order = o.order })
	f.BackgroundTransparency = o.color and 0 or 1
	local l = UI.listLayout(f, o.gap or 6, true)
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	if o.auto then
		f.AutomaticSize = Enum.AutomaticSize.X
	end
	if o.pad then
		UI.pad(f, o.pad, 0, o.pad, 0)
	end
	return f
end

function UI.text(parent, text, o)
	o = o or {}
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Text = text
	l.Font = o.bold and T.fontBold or T.font
	l.TextSize = (o.size or 13) + 1
	l.TextColor3 = o.color or T.text
	l.TextXAlignment = o.align or Enum.TextXAlignment.Left
	l.TextYAlignment = o.valign or Enum.TextYAlignment.Center
	l.TextWrapped = o.wrap ~= false
	l.RichText = o.rich or false
	l.LayoutOrder = o.order or 0
	if o.h then
		l.Size = o.width or UDim2.new(1, 0, 0, o.h)
	else
		l.Size = o.width or UDim2.new(1, 0, 0, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
	end
	if o.position then
		l.Position = o.position
	end
	l.Parent = parent
	return l
end

-- Styles de bouton : fond, texte, contour (le contour plus sombre donne l'effet "bonbon" en relief)
local BUTTON_STYLES = {
	primary = function() return T.accent, Color3.new(1, 1, 1) end,
	ok = function() return T.mint, Palette.ink end,
	danger = function() return T.coral, Color3.new(1, 1, 1) end,
	warn = function() return T.orange, Palette.ink end,
	violet = function() return T.violet, Color3.new(1, 1, 1) end,
	yellow = function() return T.yellow, Palette.ink end,
	ghost = function() return Color3.new(1, 1, 1), T.text end,
}

-- style : "primary" | "ok" | "danger" | "warn" | "violet" | "yellow" | "ghost"
function UI.button(parent, text, callback, o)
	o = o or {}
	local style = o.style or "ghost"
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Text = text
	b.Font = T.fontBold
	b.TextSize = (o.textSize or 12) + 2
	b.BorderSizePixel = 0
	b.LayoutOrder = o.order or 0
	local bg, fg = (BUTTON_STYLES[style] or BUTTON_STYLES.ghost)()
	local strokeColor = style == "ghost" and T.border or shade(bg, 0.7)
	if o.disabled then
		bg, fg, strokeColor = Color3.fromRGB(226, 232, 246), Color3.fromRGB(150, 158, 190), Color3.fromRGB(205, 213, 235)
	end
	b.BackgroundColor3 = bg
	b.TextColor3 = fg
	if o.size then
		b.Size = o.size
	else
		b.Size = UDim2.new(0, 0, 0, o.h or 30)
		b.AutomaticSize = Enum.AutomaticSize.X
		UI.pad(b, 14, 0, 14, 0)
	end
	if o.position then
		b.Position = o.position
	end
	if o.anchor then
		b.AnchorPoint = o.anchor
	end
	UI.corner(b, 11)
	UI.stroke(b, strokeColor, 2.5)
	local scale = Instance.new("UIScale")
	scale.Parent = b
	if not o.disabled then
		b.MouseEnter:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Scale = 1.06 }):Play()
			TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = shade(bg, 1.08) }):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.15, Enum.EasingStyle.Quad), { Scale = 1 }):Play()
			TweenService:Create(b, TweenInfo.new(0.15), { BackgroundColor3 = bg }):Play()
		end)
		b.MouseButton1Down:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.07), { Scale = 0.93 }):Play()
		end)
		b.MouseButton1Up:Connect(function()
			TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.04 }):Play()
		end)
		b.MouseButton1Click:Connect(function()
			if callback then
				task.spawn(callback)
			end
		end)
	end
	b.Parent = parent
	return b
end

function UI.scroll(parent, o)
	o = o or {}
	local s = Instance.new("ScrollingFrame")
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = o.size or UDim2.fromScale(1, 1)
	s.Position = o.position or UDim2.new()
	s.ScrollBarThickness = 6
	s.ScrollBarImageColor3 = T.accent
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	UI.listLayout(s, o.gap or 8)
	UI.pad(s, o.pad or 0, o.pad or 0, (o.pad or 0) + 8, o.pad or 0)
	return s
end

-- Carte blanche arrondie avec contour coloré
function UI.card(parent, o)
	o = o or {}
	local c = UI.vstack(parent, { color = o.color or T.card, round = 14, stroke = true, pad = o.pad or 12, gap = o.gap or 6, order = o.order })
	return c
end

-- Barre de progression ronde
function UI.bar(parent, o)
	o = o or {}
	local height = 12
	local bg = UI.frame(parent, { color = T.surface3, size = o.size or UDim2.new(1, 0, 0, height), round = 99, order = o.order })
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = o.color or T.accent
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bg
	UI.corner(fill, 99)
	local obj = { frame = bg, fill = fill }
	function obj.set(frac, color)
		frac = math.clamp(frac or 0, 0, 1)
		TweenService:Create(fill, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(math.max(frac, 0.03), 1) }):Play()
		if color then
			fill.BackgroundColor3 = color
		end
	end
	return obj
end

-- Ligne "libellé ........ valeur"
function UI.row(parent, left, right, o)
	o = o or {}
	local r = UI.frame(parent, { color = T.surface, size = UDim2.new(1, 0, 0, o.h or 24), order = o.order })
	r.BackgroundTransparency = 1
	UI.text(r, left, { h = o.h or 24, width = UDim2.new(0.6, 0, 1, 0), color = o.leftColor or T.muted, wrap = false })
	local v = UI.text(r, right, { h = o.h or 24, width = UDim2.new(0.4, 0, 1, 0), position = UDim2.fromScale(0.6, 0), align = Enum.TextXAlignment.Right, color = o.color or T.text, bold = true, wrap = false })
	return v
end

-- Titre de section avec une petite icône illustrée (emoji) selon le mot-clé
local SECTION_ICONS = {
	{ "outil", "🛠️" }, { "câbl", "🔌" }, { "salle", "🏠" }, { "alimentation", "⚡" }, { "électr", "⚡" }, { "refroid", "❄️" },
	{ "réseau", "🌐" }, { "supervision", "📺" }, { "rack", "🗄️" }, { "entreprise", "🏢" }, { "capacité", "📊" }, { "métier", "👷" },
	{ "employé", "🧑‍💻" }, { "candidat", "📝" }, { "automat", "🤖" }, { "financ", "🏦" }, { "classement", "🏆" }, { "coop", "🤝" },
	{ "datacenter", "🏙️" }, { "alerte", "🚨" }, { "objectif", "🎯" }, { "guide", "📖" }, { "niveau", "⭐" }, { "simulation", "📡" },
	{ "skin", "🎨" }, { "thème", "🎨" }, { "décor", "🪴" },
}
local function iconFor(title)
	local t = string.lower(title)
	for _, e in ipairs(SECTION_ICONS) do
		if string.find(t, e[1], 1, true) then
			return e[2]
		end
	end
	return "✨"
end

function UI.section(parent, title, o)
	o = o or {}
	return UI.text(parent, (o.icon or iconFor(title)) .. "  " .. title, { size = 15, bold = true, color = T.text, h = 26, order = o.order })
end

-- Pastille d'état
function UI.pill(parent, text, color, o)
	o = o or {}
	local p = Instance.new("TextLabel")
	p.BackgroundColor3 = color or T.surface3
	p.BackgroundTransparency = 0.8
	p.TextColor3 = color and shade(color, 0.75) or T.text
	p.Text = text
	p.Font = T.fontBold
	p.TextSize = 13
	p.Size = UDim2.new(0, 0, 0, 22)
	p.AutomaticSize = Enum.AutomaticSize.X
	p.LayoutOrder = o.order or 0
	UI.pad(p, 10, 0, 10, 0)
	UI.corner(p, 99)
	p.Parent = parent
	return p
end

-- Onglets : names = liste de {id, label}
function UI.tabs(parent, names, active, onChange)
	local row = UI.hstack(parent, { h = 32, gap = 4 })
	for _, n in ipairs(names) do
		UI.button(row, n.label, function()
			onChange(n.id)
		end, { style = n.id == active and "primary" or "ghost", h = 30 })
	end
	return row
end

-- Champ numérique avec - / +
function UI.stepper(parent, value, step, min, max, onChange, fmt)
	local row = UI.hstack(parent, { h = 30, gap = 4, auto = true })
	UI.button(row, "−", function()
		onChange(math.max(min, value - step))
	end, { size = UDim2.new(0, 30, 0, 30), style = "warn" })
	UI.text(row, fmt and fmt(value) or tostring(value), { h = 30, width = UDim2.new(0, 70, 0, 30), align = Enum.TextXAlignment.Center, bold = true })
	UI.button(row, "+", function()
		onChange(math.min(max, value + step))
	end, { size = UDim2.new(0, 30, 0, 30), style = "ok" })
	return row
end

function UI.statusColor(kind)
	if kind == "ok" then
		return T.ok
	elseif kind == "warn" then
		return T.warn
	elseif kind == "error" or kind == "failed" then
		return T.error
	end
	return T.muted
end

-- Ouverture "rebond" d'une fenêtre (UIScale déjà ajouté ou créé ici)
function UI.popOpen(frame)
	local s = frame:FindFirstChild("PopScale") or Instance.new("UIScale")
	s.Name = "PopScale"
	s.Scale = 0.88
	s.Parent = frame
	TweenService:Create(s, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

return UI
