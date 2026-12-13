-- Per-turn resolution of the Night Parade of Demons (round 853): at the 1st and 2nd turn start after casting, one more stack of yokai arrives; at the 3rd turn start dawn breaks and they all leave.
-- Resolved "once per side per turn", written like Atlantis combat/aomReturn.lua (and aomFavor.lua): every unit counts the turns it has seen (AOM_JAP_HYAKKI_SEEN),
-- and the first unit of a side that finds "my turn count > turns resolved (AOM_JAP_HYAKKI_TICK)" handles that turn.
local Base = require("battleEvent/battleEvent")
local L = require("aom-takamagahara:lib/aomJapHyakkiLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local budget = unit:getBonusesValue({ type = L.BUDGET })
	if budget <= 0 then return end

	local seen = unit:getBonusesValue({ type = L.SEEN }) + 1
	L.setValue(server, battle, unit, L.SEEN, seen)

	local side = unit:getSide()
	local units = battle:getUnitsIf(function(u)
		return u:isAlive() and u:getSide() == side and u:getBonusesValue({ type = L.BUDGET }) > 0
	end)
	local done = 0
	for _, u in ipairs(units) do done = math.max(done, u:getBonusesValue({ type = L.TICK })) end
	if done >= seen then return end
	for _, u in ipairs(units) do L.setValue(server, battle, u, L.TICK, seen) end

	if seen >= L.ROUNDS then      -- Dawn: the yokai leave, nothing more is resolved afterwards
		L.dawn(server, battle, side)
		for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)) do L.setValue(server, battle, u, L.BUDGET, 0) end
		return
	end
	local left = L.ROUNDS - seen
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:hasBonuses({ type = L.LEFT }) end)) do
		L.setValue(server, battle, u, L.LEFT, left, true)
	end
	L.drop(server, battle, side, budget, left, seen)
end

return Script
