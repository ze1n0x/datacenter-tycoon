--[[
	UI : boîte à outils d'interface (thème sombre, minimaliste, angles légèrement arrondis).
	Tous les composants sont créés par code : aucun asset externe.
]]

local TweenService = game:GetService("TweenService")

local UI = {}

UI.theme = {
	bg = Color3.fromRGB(13, 16, 20),
	surface = Color3.fromRGB(21, 26, 33),
	surface2 = Color3.fromRGB(30, 37, 46),
	surface3 = Color3.fromRGB(40, 49, 61),
	border = Color3.fromRGB(46, 56, 69),
	text = Color3.fromRGB(230, 234, 240),
	muted = Color3.fromRGB(138, 148, 163),
	accent = Color3.fromRGB(56, 214, 224),
	ok = Color3.fromRGB(61, 220, 132),
	warn = Color3.fromRGB(255, 176, 32),
	error = Color3.fromRGB(255, 82, 82),
	font = Enum.Font.GothamMedium,
	fontBold = Enum.Font.GothamBold,
	radius = 4,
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
		if it[1].Parent == nil and not it[1]:IsDescendantOf(game) then
			table.remove(accentItems, i)
		else
			it[1][it[2]] = color
		end
	end
end

local function apply(inst, props)
	if props then
		for k, v in pairs(props) do
			inst[k] = v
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
	s.Thickness = thickness or 1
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
	l.TextSize = o.size or 13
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

local function shade(c, f)
	return Color3.new(math.clamp(c.R * f, 0, 1), math.clamp(c.G * f, 0, 1), math.clamp(c.B * f, 0, 1))
end

-- style : "primary" | "ghost" | "danger" | "ok"
function UI.button(parent, text, callback, o)
	o = o or {}
	local style = o.style or "ghost"
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.Text = text
	b.Font = T.fontBold
	b.TextSize = o.textSize or 12
	b.BorderSizePixel = 0
	b.LayoutOrder = o.order or 0
	local bg, fg
	if style == "primary" then
		bg, fg = T.accent, Color3.fromRGB(8, 14, 18)
	elseif style == "danger" then
		bg, fg = Color3.fromRGB(96, 34, 38), Color3.fromRGB(255, 190, 190)
	elseif style == "ok" then
		bg, fg = Color3.fromRGB(26, 84, 56), Color3.fromRGB(190, 255, 215)
	else
		bg, fg = T.surface3, T.text
	end
	if o.disabled then
		bg = T.surface2
		fg = T.muted
	end
	b.BackgroundColor3 = bg
	b.TextColor3 = fg
	if o.size then
		b.Size = o.size
	else
		b.Size = UDim2.new(0, 0, 0, o.h or 28)
		b.AutomaticSize = Enum.AutomaticSize.X
		UI.pad(b, 12, 0, 12, 0)
	end
	if o.position then
		b.Position = o.position
	end
	if o.anchor then
		b.AnchorPoint = o.anchor
	end
	UI.corner(b)
	if not o.disabled then
		b.MouseEnter:Connect(function()
			TweenService:Create(b, TweenInfo.new(0.1), { BackgroundColor3 = shade(bg, 1.18) }):Play()
		end)
		b.MouseLeave:Connect(function()
			TweenService:Create(b, TweenInfo.new(0.12), { BackgroundColor3 = bg }):Play()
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
	s.ScrollBarThickness = 4
	s.ScrollBarImageColor3 = T.border
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.Parent = parent
	UI.listLayout(s, o.gap or 8)
	UI.pad(s, o.pad or 0, o.pad or 0, (o.pad or 0) + 6, o.pad or 0)
	return s
end

function UI.card(parent, o)
	o = o or {}
	local c = UI.vstack(parent, { color = o.color or T.surface2, round = true, stroke = true, pad = o.pad or 10, gap = o.gap or 6, order = o.order })
	return c
end

function UI.bar(parent, o)
	o = o or {}
	local bg = UI.frame(parent, { color = T.surface3, size = o.size or UDim2.new(1, 0, 0, 6), round = true, order = o.order })
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = o.color or T.accent
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = bg
	UI.corner(fill)
	local obj = { frame = bg, fill = fill }
	function obj.set(frac, color)
		frac = math.clamp(frac or 0, 0, 1)
		fill.Size = UDim2.fromScale(frac, 1)
		if color then
			fill.BackgroundColor3 = color
		end
	end
	return obj
end

-- Ligne "libellé ........ valeur"
function UI.row(parent, left, right, o)
	o = o or {}
	local r = UI.frame(parent, { color = T.surface, size = UDim2.new(1, 0, 0, o.h or 22), order = o.order })
	r.BackgroundTransparency = 1
	UI.text(r, left, { h = o.h or 22, width = UDim2.new(0.6, 0, 1, 0), color = o.leftColor or T.muted, wrap = false })
	local v = UI.text(r, right, { h = o.h or 22, width = UDim2.new(0.4, 0, 1, 0), position = UDim2.fromScale(0.6, 0), align = Enum.TextXAlignment.Right, color = o.color or T.text, bold = true, wrap = false })
	return v
end

function UI.section(parent, title, o)
	o = o or {}
	local t = UI.text(parent, string.upper(title), { size = 11, bold = true, color = T.muted, h = 20, order = o.order })
	return t
end

-- Pastille d'état
function UI.pill(parent, text, color, o)
	o = o or {}
	local p = Instance.new("TextLabel")
	p.BackgroundColor3 = color or T.surface3
	p.BackgroundTransparency = 0.75
	p.TextColor3 = color or T.text
	p.Text = text
	p.Font = T.fontBold
	p.TextSize = 11
	p.Size = UDim2.new(0, 0, 0, 20)
	p.AutomaticSize = Enum.AutomaticSize.X
	p.LayoutOrder = o.order or 0
	UI.pad(p, 8, 0, 8, 0)
	UI.corner(p, 3)
	p.Parent = parent
	return p
end

-- Onglets : retourne { setActive } ; names = liste de {id, label}
function UI.tabs(parent, names, active, onChange)
	local row = UI.hstack(parent, { h = 30, gap = 4 })
	local buttons = {}
	for _, n in ipairs(names) do
		local b = UI.button(row, n.label, function()
			onChange(n.id)
		end, { style = n.id == active and "primary" or "ghost", h = 28 })
		buttons[n.id] = b
	end
	return row
end

-- Champ numérique avec - / +
function UI.stepper(parent, value, step, min, max, onChange, fmt)
	local row = UI.hstack(parent, { h = 26, gap = 4, auto = true })
	UI.button(row, "-", function()
		onChange(math.max(min, value - step))
	end, { size = UDim2.new(0, 26, 0, 26) })
	UI.text(row, fmt and fmt(value) or tostring(value), { h = 26, width = UDim2.new(0, 56, 0, 26), align = Enum.TextXAlignment.Center, bold = true })
	UI.button(row, "+", function()
		onChange(math.min(max, value + step))
	end, { size = UDim2.new(0, 26, 0, 26) })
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

return UI
