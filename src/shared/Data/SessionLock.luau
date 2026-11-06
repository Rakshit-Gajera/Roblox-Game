--!strict
--[[
	SessionLock — decides who may write a player's save (prompt §14.5).

	The DataStore record looks like: { data = <profile>, lock = { jobId, time }?, savedAt }.
	  * A server "takes" the lock when the player joins and refreshes `time` on every autosave.
	  * Another server may only take it if the lock is missing or EXPIRED (that server crashed
	    without releasing). Otherwise it waits and retries.
	  * A server only writes if it still owns the lock; if someone else took it, it stops saving
	    for that player (and kicks them, since they're clearly playing elsewhere).
	These are the rules the UpdateAsync callbacks in DataService follow. Pure and tested.
]]

local SessionLock = {}

export type Lock = { jobId: string, time: number }
export type Record = { data: any, lock: Lock?, savedAt: number? }

export type AcquireResult = "new" | "ok" | "expired" | "locked"

--- Try to take the lock. Returns the record to write (or nil to cancel) and why.
function SessionLock.tryAcquire(
	record: any,
	jobId: string,
	now: number,
	expireSeconds: number
): (Record?, AcquireResult)
	if typeof(record) ~= "table" then
		return { data = nil, lock = { jobId = jobId, time = now }, savedAt = now }, "new"
	end
	local lock = record.lock
	local result: AcquireResult = "ok"
	if typeof(lock) == "table" and lock.jobId ~= jobId then
		if now - (lock.time or 0) < expireSeconds then
			return nil, "locked"
		end
		result = "expired" -- the other server vanished without releasing; take over
	end
	record.lock = { jobId = jobId, time = now }
	return record, result
end

--- Does this server hold the lock?
function SessionLock.owns(record: any, jobId: string): boolean
	return typeof(record) == "table" and typeof(record.lock) == "table" and record.lock.jobId == jobId
end

--- Save `data` if we still own the lock. release = true also frees the lock (player left).
--- Returns the record to write, or nil if we lost the lock (don't write!).
function SessionLock.write(record: any, jobId: string, now: number, data: any, release: boolean): Record?
	if not SessionLock.owns(record, jobId) then
		return nil
	end
	record.data = data
	record.savedAt = now
	record.lock = if release then nil else { jobId = jobId, time = now }
	return record
end

return SessionLock
