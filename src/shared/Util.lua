--[[
	Util : fonctions utilitaires pures (copie, format, maths).
]]

local Util = {}

function Util.deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in pairs(t) do
		out[k] = Util.deepCopy(v)
	end
	return out
end

function Util.clamp(v, a, b)
	if v < a then
		return a
	elseif v > b then
		return b
	end
	return v
end

function Util.round(v, decimals)
	local m = 10 ^ (decimals or 0)
	return math.floor(v * m + 0.5) / m
end

function Util.count(t)
	local n = 0
	for _ in pairs(t) do
		n += 1
	end
	return n
end

function Util.sortedKeys(t)
	local keys = {}
	for k in pairs(t) do
		table.insert(keys, k)
	end
	table.sort(keys, function(a, b)
		return tostring(a) < tostring(b)
	end)
	return keys
end

-- Nombre fini garanti (protège contre NaN / inf venant d'un client malveillant)
function Util.isFiniteNumber(v)
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local SUFFIXES = { "", "K", "M", "B", "T", "Qa" }

function Util.formatNumber(v, decimals)
	decimals = decimals or 1
	local neg = v < 0
	v = math.abs(v)
	local i = 1
	while v >= 1000 and i < #SUFFIXES do
		v /= 1000
		i += 1
	end
	local s
	if i == 1 then
		s = string.format("%." .. (v >= 100 and 0 or decimals) .. "f", v)
		if decimals > 0 and v < 100 then
			s = s:gsub("%.?0+$", "")
		end
	else
		s = string.format("%." .. (v >= 100 and 0 or decimals) .. "f", v) .. SUFFIXES[i]
	end
	return (neg and "-" or "") .. s
end

function Util.formatMoney(v)
	local neg = v < 0
	local s = "$" .. Util.formatNumber(math.abs(v), 2)
	return neg and ("-" .. s) or s
end

function Util.formatPower(watts)
	if watts >= 1e6 then
		return string.format("%.2f MW", watts / 1e6)
	elseif watts >= 1000 then
		return string.format("%.1f kW", watts / 1000)
	end
	return string.format("%d W", math.floor(watts + 0.5))
end

function Util.formatBandwidth(mbps)
	if mbps >= 1e6 then
		return string.format("%.1f Tbps", mbps / 1e6)
	elseif mbps >= 1000 then
		return string.format("%.1f Gbps", mbps / 1000)
	end
	return string.format("%d Mbps", math.floor(mbps + 0.5))
end

function Util.formatStorage(tb)
	if tb >= 1000 then
		return string.format("%.2f PB", tb / 1000)
	elseif tb >= 1 then
		return string.format("%.1f TB", tb)
	end
	return string.format("%d GB", math.floor(tb * 1000 + 0.5))
end

function Util.formatDuration(seconds)
	seconds = math.max(0, math.floor(seconds + 0.5))
	if seconds >= 3600 then
		return string.format("%dh%02d", seconds // 3600, (seconds % 3600) // 60)
	elseif seconds >= 60 then
		return string.format("%dm%02d", seconds // 60, seconds % 60)
	end
	return seconds .. "s"
end

function Util.formatTemp(c)
	return string.format("%.1f°C", c)
end

return Util
