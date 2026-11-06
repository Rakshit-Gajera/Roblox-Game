-- Save data: template, migrations, session locks.
local Template = requireShared(Shared.Data.Template)
local Migrations = requireShared(Shared.Data.Migrations)
local SessionLock = requireShared(Shared.Data.SessionLock)

test("a missing save becomes a fresh template", function()
	local data, status = Migrations.migrate(nil, 1000)
	expect(status).toBe("new")
	expect(data.cash).toBe(0)
	expect(data.rank).toBe(1)
	expect(data.version).toBe(Template.VERSION)
	expect(data.rest.lastSeen).toBe(1000)
end)

test("reconcile adds missing fields without touching existing ones", function()
	local old = { version = Template.VERSION, cash = 777, upgrades = { Speed = 3 } }
	local data, status = Migrations.migrate(old, 50)
	expect(status).toBe("ok")
	expect(data.cash).toBe(777)
	expect(data.upgrades.Speed).toBe(3)
	expect(data.upgrades.Capacity).toBe(0) -- filled in
	expect(data.stats.heists).toBe(0)
	expect(typeof(data.mastery)).toBe("table")
end)

test("migration steps run in order up to the target version", function()
	local steps = {
		[1] = function(d)
			d.cash = d.money
			d.money = nil
		end,
		[2] = function(d)
			d.cash *= 2
		end,
	}
	local old = { version = 1, money = 50 }
	local data, status = Migrations.migrate(old, 0, steps, 3)
	expect(status).toBe("migrated")
	expect(data.version).toBe(3)
	expect(data.cash).toBe(100)
	expect(data.money).toBe(nil)
end)

test("a save from a newer version is left alone", function()
	local future = { version = Template.VERSION + 5, cash = 123, shinyNewField = true }
	local data, status = Migrations.migrate(future, 0)
	expect(status).toBe("future")
	expect(data.shinyNewField).toBe(true)
end)

test("session lock: new, own, locked, expired", function()
	local rec, why = SessionLock.tryAcquire(nil, "A", 100, 300)
	expect(why).toBe("new")
	expect(SessionLock.owns(rec, "A")).toBeTruthy()

	-- another server can't take a fresh lock
	local r2, why2 = SessionLock.tryAcquire(rec, "B", 150, 300)
	expect(r2).toBe(nil)
	expect(why2).toBe("locked")

	-- the same server re-acquiring is fine
	local _, why3 = SessionLock.tryAcquire(rec, "A", 160, 300)
	expect(why3).toBe("ok")

	-- after it expires, B may take over
	local r4, why4 = SessionLock.tryAcquire(rec, "B", 160 + 301, 300)
	expect(why4).toBe("expired")
	expect(SessionLock.owns(r4, "B")).toBeTruthy()
end)

test("session lock: only the owner may write; release clears the lock", function()
	local rec = SessionLock.tryAcquire(nil, "A", 0, 300)
	expect(SessionLock.write(rec, "B", 10, { cash = 1 }, false)).toBe(nil)
	local saved = SessionLock.write(rec, "A", 10, { cash = 5 }, false)
	expect(saved.data.cash).toBe(5)
	expect(saved.lock.time).toBe(10)
	local released = SessionLock.write(saved, "A", 20, { cash = 6 }, true)
	expect(released.lock).toBe(nil)
	-- after release anyone can take it immediately
	local _, why = SessionLock.tryAcquire(released, "B", 21, 300)
	expect(why).toBe("ok")
end)
