--!strict
--[[
	Getaway Chase (prompt §4.1 step 7, M9): after you escape, a short drive in the van.
	Three lanes. Dodge police cars and barriers, hit ramps to fly over trouble, grab cash bags.
	Crashing spills some loot; bags add a bonus. The Driver specialty forgives your first crash.

	Like the mini-games, the course comes from a seed and the server replays your lane changes
	(Logic/Chase) — so the result can't be faked.
]]

return {
	Enabled = true,
	Duration = 20, -- seconds of driving
	Lanes = 3,
	FirstEventAt = 2.2, -- seconds before the first obstacle
	GapMin = 0.95, -- seconds between events
	GapMax = 1.45,
	CashChance = 0.3, -- chance an event is a cash bag (else an obstacle or a ramp)
	RampChance = 0.15,
	JumpTime = 1.1, -- seconds in the air after a ramp (crashes ignored, bags still grabbed)

	BagBonus = 0.03, -- +3% payout per bag
	CrashSpill = 0.06, -- −6% per crash ("loot spills out the back")
	MinMult = 0.8,
	MaxMult = 1.3,

	MinLaneChangeGap = 0.08, -- faster inputs than this aren't humanly possible
	MaxInputs = 80,
	Speed = 70, -- studs per second (for drawing only)
	LaneWidth = 8,
}
