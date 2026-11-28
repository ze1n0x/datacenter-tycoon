--[[
	Signal : mini système d'événements local (client).
]]

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ handlers = {} }, Signal)
end

-- Retourne une fonction de déconnexion
function Signal:connect(fn)
	local entry = { fn = fn }
	table.insert(self.handlers, entry)
	return function()
		local i = table.find(self.handlers, entry)
		if i then
			table.remove(self.handlers, i)
		end
	end
end

function Signal:fire(...)
	for _, h in ipairs(table.clone(self.handlers)) do
		task.spawn(h.fn, ...)
	end
end

return Signal
