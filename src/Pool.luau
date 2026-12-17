--!strict
local Pool = {}

Pool.limit = 64

local stores: { [string]: { Instance } } = {}

function Pool.take<T>(kind: string, create: () -> T): T
	local list = stores[kind]
	if list and #list > 0 then
		return (table.remove(list) :: any) :: T
	end
	return create()
end

function Pool.give(kind: string, item: Instance)
	local list = stores[kind]
	if not list then
		list = {}
		stores[kind] = list
	end
	if Pool.limit <= 0 or #list >= Pool.limit then
		item:Destroy()
		return
	end
	item.Parent = nil
	table.insert(list, item)
end

function Pool.size(kind: string): number
	local list = stores[kind]
	return if list then #list else 0
end

function Pool.clear(kind: string?)
	for name, list in stores do
		if kind == nil or name == kind then
			for _, item in list do
				item:Destroy()
			end
			stores[name] = nil
		end
	end
end

return Pool
