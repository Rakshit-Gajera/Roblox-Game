--!strict
--[[
	Security — laser beams and heavy loot rules (Museum, M9). Pure, so it can be tested.

	A laser def (from a layout): { a, b, period?, onTime?, offset?, move? }
	  * no period          → always on
	  * period + onTime    → on for `onTime` seconds out of every `period` (shifted by `offset`)
	  * move               → always on, sliding from a/b to a+move/b+move and back over `period`
]]

local Security = {}

Security.BEAM_REACH = 1.0 -- how close (sideways) your body has to be to a beam to touch it
Security.FEET_BELOW_ROOT = 3 -- a standard character's feet are ~3 studs below its root
Security.HEAD_ABOVE_ROOT = 1.6

function Security.laserOn(l: any, t: number): boolean
	if l.move or not l.period then
		return true
	end
	local phase = (t + (l.offset or 0)) % l.period
	return phase < (l.onTime or l.period)
end

--- Where the beam is at time t (moving beams slide back and forth smoothly).
function Security.segment(l: any, t: number): (Vector3, Vector3)
	if not l.move then
		return l.a, l.b
	end
	local f = 0.5 - 0.5 * math.cos(2 * math.pi * t / (l.period or 6))
	return l.a + l.move * f, l.b + l.move * f
end

--- Does a body with its root at `root` touch the beam a→b? (Jump high enough and you clear it.)
function Security.touches(a: Vector3, b: Vector3, root: Vector3): boolean
	-- (plain arithmetic, so the same code runs in the test harness)
	local abx, aby, abz = b.X - a.X, b.Y - a.Y, b.Z - a.Z
	local len2 = abx * abx + abz * abz
	local t = 0
	if len2 > 0 then
		t = math.clamp(((root.X - a.X) * abx + (root.Z - a.Z) * abz) / len2, 0, 1)
	end
	local cx, cy, cz = a.X + abx * t, a.Y + aby * t, a.Z + abz * t
	local side = math.sqrt((root.X - cx) ^ 2 + (root.Z - cz) ^ 2)
	if side > Security.BEAM_REACH then
		return false
	end
	local feet = root.Y - Security.FEET_BELOW_ROOT + 0.2
	local head = root.Y + Security.HEAD_ABOVE_ROOT
	return cy >= feet and cy <= head
end

--- Heavy loot: who can move it? A cart close by, or a crewmate helping.
--- Returns "cart", "team" or nil (too heavy alone).
function Security.liftMode(cartNear: boolean, helperNear: boolean): string?
	if cartNear then
		return "cart"
	elseif helperNear then
		return "team"
	end
	return nil
end

Security.CartSpeed = 0.65 -- walk-speed multiplier while pushing a cart
Security.TeamSpeed = 0.75 -- while carrying a statue with a crewmate nearby
Security.HelperRange = 14 -- the crewmate must stay this close...
Security.HelperGrace = 2 -- ...or after this many seconds the statue slips

return Security
