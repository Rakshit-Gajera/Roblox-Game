--!strict
-- Small text formatting helpers shared by server messages and client UI.

local Format = {}

--- 1234567 → "1,234,567"
function Format.commas(n: number): string
	local s = tostring(math.floor(math.abs(n)))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return (if n < 0 then "-" else "") .. out
end

--- 1234 → "$1,234"
function Format.cash(n: number): string
	return "$" .. Format.commas(n)
end

--- 0.25 → "+25%"
function Format.percentBonus(x: number): string
	return string.format("+%d%%", math.floor(x * 100 + 0.5))
end

return Format
