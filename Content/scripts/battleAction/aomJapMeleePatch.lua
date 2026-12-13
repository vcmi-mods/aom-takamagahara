local Script = setmetatable({}, {__index = Base})
Script.__index = Script

--- Takamagahara: patch of the engine's melee attack action (battle actions are Lua scripts since 2026-12)
---   Surge (Kuro-bozu, marker AOM_JAP_KNOCK): after this melee attack, the single-hex main target is pushed 1 hex away from the Kuro-bozu,
---     using the engine's movement (it triggers quicksand, land mines etc. on the landing hex).
---   Yabusame (Yabusame Rider): no melee for the rest of the turn after using Shoot and Move.
local G = require("aom-takamagahara:combat/aomJapLib")

--- Yabusame Shoot and Move (Yabusame Rider): no melee for the rest of the turn after shooting
function Script:isAvailable(battle, unit, option)
	if unit:hasBonuses({ type = "AOM_JAP_SHOT_DONE" }) then return false end
	return Base.isAvailable(self, battle, unit, option)
end
function Script:validate(battle, action, problem)
	if action.actor:hasBonuses({ type = "AOM_JAP_SHOT_DONE" }) then
		self:addProblem(problem, "core.bonus.AOM_JAP_SKIRMISH.description.1")
		return false
	end
	return Base.validate(self, battle, action, problem)
end

function Script:afterStrike(env, battle, action, strike)
	Base.afterStrike(self, env, battle, action, strike)
	local unit = action.actor
	if not unit:isAlive() or not unit:hasBonuses({ type = "AOM_JAP_KNOCK" }) or #action.target < 2 then return end
	local v = battle:getUnitByPos(action.target[2].hex, true)
	if not G.foe(battle, unit, v) or v:getCreature():isDoubleWide() or v:isTurret() or v:isInvincible() or v:hasBonuses({ type = "SIEGE_WEAPON" }) then return end
	if G.dist(unit, v) ~= 1 then return end
	local want = 2      -- Push: landing hex 2 hexes from the Kuro-bozu
	local arr, best = battle:getAllPossibleHexes(), {}
	for i = 1, arr:size() do
		local h = arr:at(i)
		if h:isAvailable() and battle:getUnitByPos(h, true) == nil and battle:isAccessibleForUnit(v, h) then
			if G.hexDist(h, v:getPosition()) == 1 and G.hexDist(h, unit:getPosition()) >= want then best[#best + 1] = h end
		end
	end
	if #best == 0 then return end
	local dest = best[env:rngInt(1, #best)]
	env:moveUnit(v, dest)
	v = battle:getUnitByID(v:unitID())
	if v ~= nil and v:isAlive() then
		env:addBattleLogLine({ append = { "core.bonus.AOM_JAP_LOG.description.11" },
			replaceStrings = { unit:getCreature():getNameTextID(unit:getCount()), v:getCreature():getNameTextID(v:getCount()) } })
	end
end

return Script
