-- M9: Museum lasers and heavy statues.
local Security = requireShared(Shared.Logic.Security)
local Loot = requireShared(Shared.Config.Loot)
local Targets = requireShared(Shared.Config.Targets)

test("lasers: always on, blinking and moving", function()
	expect(Security.laserOn({ a = Vector3.new(), b = Vector3.new() }, 123)).toBeTruthy()
	local blink = { period = 4, onTime = 2.5, offset = 0 }
	expect(Security.laserOn(blink, 1)).toBeTruthy()
	expect(Security.laserOn(blink, 3)).toBeFalsy()
	expect(Security.laserOn(blink, 5)).toBeTruthy()
	expect(Security.laserOn({ period = 4, onTime = 2.5, offset = 2 }, 1)).toBeFalsy()
	local sweep = { a = Vector3.new(-6, 1, -5), b = Vector3.new(6, 1, -5), move = Vector3.new(0, 0, 10), period = 6 }
	local a0 = Security.segment(sweep, 0)
	local a3 = Security.segment(sweep, 3)
	expect(a0.Z).toBeNear(-5)
	expect(a3.Z).toBeNear(5)
	expect(Security.laserOn(sweep, 2.9)).toBeTruthy()
end)

test("lasers: walking into a beam touches it; far away or jumping over doesn't", function()
	local a, b = Vector3.new(-4, 1, 10), Vector3.new(4, 1, 10)
	expect(Security.touches(a, b, Vector3.new(0, 3, 10.4))).toBeTruthy() -- standing in it
	expect(Security.touches(a, b, Vector3.new(0, 3, 12))).toBeFalsy() -- 2 studs away
	expect(Security.touches(a, b, Vector3.new(6, 3, 10))).toBeFalsy() -- past the end
	expect(Security.touches(a, b, Vector3.new(0, 7, 10))).toBeFalsy() -- mid-jump: feet above a low beam
	local high = Vector3.new(-4, 3.4, 10)
	expect(Security.touches(high, Vector3.new(4, 3.4, 10), Vector3.new(0, 3, 10))).toBeTruthy()
end)

test("heavy statues need a cart or a friend", function()
	expect(Security.liftMode(true, false)).toBe("cart")
	expect(Security.liftMode(false, true)).toBe("team")
	expect(Security.liftMode(false, false)).toBe(nil)
	expect(Security.CartSpeed < 1 and Security.TeamSpeed < 1).toBeTruthy()
end)

test("museum statues are real heavy items, and every layout's heavy entries point at them", function()
	for _, target in Targets.List do
		if target.enabled then
			local layout = requireShared(Shared.Layouts[target.layout])
			for _, v in layout.Variants do
				for _, h in v.heavy or {} do
					local item = Loot.ById[h.item]
					assert(item, v.name .. ": unknown heavy item " .. h.item)
					assert(table.find(item.tags, "statue"), h.item .. " isn't tagged statue")
				end
				if v.heavy and #v.heavy > 0 then
					assert(v.carts and #v.carts > 0, v.name .. ": heavy loot but no cart")
				end
				for _, l in v.lasers or {} do
					assert(l.a and l.b, v.name .. ": laser without ends")
				end
			end
		end
	end
end)
