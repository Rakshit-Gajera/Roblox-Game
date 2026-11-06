--!strict
--[[
	EconomyService — the only place cash is added or spent (prompt §12, §14.4).
	Every source and sink is logged to analytics (TelemetryService) so the Creator Dashboard
	shows where cash comes from and goes. Shows Cash and Rank on the player list.
]]

local EconomyService = {} :: any
local services: any

local leaderstats: { [Player]: { cash: IntValue, rank: StringValue } } = {}

local function profileOf(player: Player): any
	return services.DataService:Get(player)
end

function EconomyService:UpdateLeaderstats(player: Player)
	local p = profileOf(player)
	local ls = leaderstats[player]
	if p and ls then
		ls.cash.Value = p.cash
		ls.rank.Value = (if p.infamy > 0 then "★" .. p.infamy .. " " else "") .. tostring(p.rank)
	end
end

function EconomyService:GetCash(player: Player): number
	local p = profileOf(player)
	return if p then p.cash else 0
end

--- Give cash. transactionType e.g. "Gameplay"; sku e.g. "Heist_CornerShop".
function EconomyService:AddCash(player: Player, amount: number, transactionType: string, sku: string?): number
	local p = profileOf(player)
	if not p or amount <= 0 then
		return if p then p.cash else 0
	end
	amount = math.floor(amount)
	p.cash += amount
	p.stats.cashEarned += amount
	services.TelemetryService:Economy(player, "Source", amount, p.cash, transactionType, sku)
	self:UpdateLeaderstats(player)
	services.DataService:Changed(player)
	return p.cash
end

--- Spend cash if the player has enough. Returns true on success.
function EconomyService:SpendCash(player: Player, amount: number, transactionType: string, sku: string?): boolean
	local p = profileOf(player)
	if not p or amount < 0 or p.cash < amount then
		return false
	end
	amount = math.floor(amount)
	p.cash -= amount
	p.stats.cashSpent += amount
	services.TelemetryService:Economy(player, "Sink", amount, p.cash, transactionType, sku)
	self:UpdateLeaderstats(player)
	services.DataService:Changed(player)
	return true
end

function EconomyService:Init(s)
	services = s
end

function EconomyService:Start()
	services.DataService:OnLoaded(function(player: Player)
		if leaderstats[player] or not player.Parent then
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		local rank = Instance.new("StringValue")
		rank.Name = "Rank"
		rank.Parent = folder
		local cash = Instance.new("IntValue")
		cash.Name = "Cash"
		cash.Parent = folder
		folder.Parent = player
		leaderstats[player] = { cash = cash, rank = rank }
		self:UpdateLeaderstats(player)
	end)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		leaderstats[player] = nil
	end)
end

return EconomyService
