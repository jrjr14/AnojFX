local Scope = {}
Scope.__index = Scope

local function clean(item)
	local kind = typeof(item)
	if kind == "Instance" then
		item:Destroy()
	elseif kind == "RBXScriptConnection" then
		item:Disconnect()
	elseif kind == "function" then
		item()
	elseif kind == "thread" then
		if coroutine.status(item) == "dead" then
			return
		end
		if item == coroutine.running() then
			task.defer(task.cancel, item)
		else
			task.cancel(item)
		end
	elseif kind == "table" then
		if type(item.Destroy) == "function" then
			item:Destroy()
		elseif type(item.destroy) == "function" then
			item:destroy()
		elseif type(item.Disconnect) == "function" then
			item:Disconnect()
		elseif type(item.Cancel) == "function" then
			item:Cancel()
		end
	end
end

function Scope.new()
	return setmetatable({
		_items = {},
		_alive = true,
	}, Scope)
end

function Scope:add<T>(item: T, cleaner: ((T) -> ())?): T
	if not self._alive then
		task.spawn(cleaner or clean, item)
		return item
	end
	table.insert(self._items, { item, cleaner })
	return item
end

function Scope:remove(item)
	for index = #self._items, 1, -1 do
		local entry = self._items[index]
		if entry[1] == item then
			table.remove(self._items, index)
			local ok, problem = pcall(entry[2] or clean, item)
			if not ok then
				warn("[AnojFX] gagal membersihkan:", problem)
			end
			return true
		end
	end
	return false
end

function Scope:keep(item)
	for index = #self._items, 1, -1 do
		if self._items[index][1] == item then
			table.remove(self._items, index)
			return true
		end
	end
	return false
end

function Scope:child()
	local child = Scope.new()
	self:add(child)
	return child
end

function Scope:isAlive(): boolean
	return self._alive
end

function Scope:destroy()
	if not self._alive then
		return
	end
	self._alive = false
	local items = self._items
	self._items = {}
	for index = #items, 1, -1 do
		local entry = items[index]
		local ok, problem = pcall(entry[2] or clean, entry[1])
		if not ok then
			warn("[AnojFX] gagal membersihkan:", problem)
		end
	end
end

Scope.Destroy = Scope.destroy
Scope.clean = clean

return Scope
