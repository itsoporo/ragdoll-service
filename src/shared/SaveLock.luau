-- Session lock for player profiles: the pure half of server/Save.luau (UpdateAsync transforms), so it is tested headlessly.
-- One session owns a profile at a time; a save from a session that lost it is refused instead of rolling back newer purchases.
local Lock = {}

-- Loading: the stored data with our lock on it, or nil (leave it alone) while another session still holds it.
function Lock.claim(old, id: string, steal: boolean?)
	local data = if type(old) == "table" then old else {}
	if data.lock and data.lock ~= id and not steal then
		return nil
	end
	data.lock = id
	return data
end

-- Saving: what to store, or nil when the stored profile is no longer ours. `release` lets the next session in.
function Lock.write(old, profile, id: string, release: boolean?)
	if type(old) ~= "table" or old.lock ~= id then
		return nil
	end
	local out = table.clone(profile)
	out.lock = if release then nil else id
	return out
end

function Lock.selfTest()
	local store = Lock.claim(nil, "A")
	assert(store and store.lock == "A", "new player")
	store = Lock.write(store, { cash = 100 }, "A")
	assert(store.cash == 100 and Lock.claim(table.clone(store), "B") == nil, "B waits while A still owns the profile")
	-- A leaves; its last save is slow. B gives up waiting, takes over and buys something.
	store = Lock.write(Lock.claim(store, "B", true), { cash = 40, unlocked = { wash = true } }, "B")
	assert(Lock.write(store, { cash = 100 }, "A", true) == nil and store.unlocked.wash, "the late save must not undo the purchase")
	store = Lock.write(store, { cash = 45 }, "B", true)
	assert(store.lock == nil and Lock.write(store, { cash = 1 }, "B") == nil, "nothing is written after the release")
	assert(Lock.claim(store, "C").cash == 45, "next session continues")
end

return Lock
