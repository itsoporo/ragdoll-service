-- Session lock for player profiles: the pure half of server/Save.luau (UpdateAsync transforms), so it is tested headlessly.
-- One session owns a profile at a time; a save from a session that lost it is refused instead of rolling back newer purchases.
-- The lock is a lease: every save renews it, and only a lease nobody renewed for LEASE seconds (a crashed server) is taken over.
-- Times are os.time() (UTC, so servers agree).
local Lock = {}

Lock.RENEW = 60 -- seconds between a server's saves of each profile
Lock.LEASE = 180 -- two whole rounds of failed saves still keep the profile

-- Loading: the stored data with our lock on it, or nil (leave it alone) while another session still holds it.
function Lock.claim(old, id: string, now: number)
	local data = if type(old) == "table" then old else {}
	local at = if type(data.lockAt) == "number" then data.lockAt else 0 -- a lock from before leases has no time: expired
	if data.lock and data.lock ~= id and now - at < Lock.LEASE then
		return nil
	end
	data.lock, data.lockAt = id, now
	return data
end

-- Saving: what to store, or nil when the stored profile is no longer ours. `release` lets the next session in.
function Lock.write(old, profile, id: string, now: number, release: boolean?)
	if type(old) ~= "table" or old.lock ~= id then
		return nil
	end
	local out = table.clone(profile)
	out.lock = if release then nil else id
	out.lockAt = if release then nil else now
	return out
end

function Lock.selfTest()
	local L = Lock.LEASE
	local store = Lock.claim(nil, "A", 0)
	assert(store and store.lock == "A", "new player")
	-- however long A plays, a session that keeps saving keeps its profile
	for t = Lock.RENEW, 10 * L, Lock.RENEW do
		assert(Lock.claim(table.clone(store), "B", t) == nil, "B waits while A renews")
		store = Lock.write(store, { cash = t }, "A", t)
	end
	local last = store.lockAt
	assert(Lock.claim(table.clone(store), "B", last + 2 * Lock.RENEW + 30) == nil, "two missed saves are not a crash")
	-- A's server dies. B takes over once the lease has run out and buys something; A's late save must not undo it.
	store = Lock.claim(store, "B", last + L)
	assert(store.lock == "B" and store.cash == last, "expired lease is taken over")
	store = Lock.write(store, { cash = 40, unlocked = { wash = true } }, "B", last + L)
	assert(Lock.write(store, { cash = 100 }, "A", last + L, true) == nil and store.unlocked.wash, "the late save must not undo the purchase")
	store = Lock.write(store, { cash = 45 }, "B", last + L + 1, true)
	assert(store.lock == nil and Lock.write(store, { cash = 1 }, "B", last + L + 2) == nil, "nothing is written after the release")
	assert(Lock.claim(store, "C", last + L + 2).cash == 45, "next session continues at once")
	assert(Lock.claim({ lock = "old", cash = 7 }, "D", 1e9).cash == 7, "a lock without a time never locks a player out")
	-- a lease that ran out but was not taken (data store outage) still belongs to its session
	assert(Lock.write(Lock.claim(nil, "E", 0), { cash = 5 }, "E", 5 * L).cash == 5, "late but still ours")
end

return Lock
