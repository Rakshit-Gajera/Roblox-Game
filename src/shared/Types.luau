--!strict
-- Shared types for remote payloads. Server builds these; client UI reads them.

export type HeistPhase = "Starting" | "Infiltrate" | "Alarm" | "Ended"

export type HeistStatePayload = {
	heistId: number,
	targetName: string,
	phase: HeistPhase,
	elapsed: number,
	parTime: number,
	escapeRemaining: number?, -- seconds left after the alarm
	securedValue: number,
	lootTarget: number,
	bagValue: number,
	bagWeight: number,
	bagCapacity: number,
	donuts: number,
	jailed: boolean,
	hidden: boolean,
	modifierName: string?,
	modifierDesc: string?,
	camerasOff: number?, -- seconds the cameras stay off (only when the target has cameras)
	disguise: number?, -- seconds of disguise left
	busy: boolean?, -- playing an objective mini-game
}

export type RecapItem = { name: string, rarity: string, value: number }

export type RecapPayload = {
	targetId: string,
	targetName: string,
	escaped: boolean,
	failReason: string?,
	elapsed: number,
	parTime: number,
	stars: { ghost: boolean, speedy: boolean, greedy: boolean },
	starCount: number,
	tags: { string },
	funnyStat: string,
	items: { RecapItem },
	securedValue: number,
	lootTarget: number,
	payout: number,
	payoutFactors: { { label: string, mult: number } },
	sessionCash: number,
	personalBest: number?, -- best escape time this session (seconds)
	isPersonalBest: boolean,
	nextUp: { string }, -- lines for the Next Up panel
}

return {}
