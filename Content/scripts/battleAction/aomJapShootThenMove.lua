--- Yabusame Shoot and Move (Yabusame Rider): click an enemy to shoot once normally; the turn does not end, and it can still move once (or wait, or defend).
--- After shooting it cannot shoot or melee again this turn (the melee and shooting action patches block it by the AOM_JAP_SHOT_DONE marker);
--- the marker is removed by the battle event aomJapSkirmish once the remaining step is done. The AI does not press buttons and shoots as before.
local Base = require("battleAction/rangedAttack")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local DONE = "AOM_JAP_SHOT_DONE"

function Script:isAvailable(battle, unit, option)
	if unit:hasBonuses({ type = DONE }) then return false end
	return Base.isAvailable(self, battle, unit, option) and unit:canMove()
end

function Script:getPriority(battle, option, unit, target)
	return 3
end

function Script:validate(battle, action, problem)
	if action.actor:hasBonuses({ type = DONE }) then return false end
	return Base.validate(self, battle, action, problem)
end

function Script:apply(env, battle, action)
	local unit = action.actor
	Base.apply(self, env, battle, action)
	if unit:isAlive() then
		env:updateUnitBonuses(unit, { { type = DONE, val = 1, duration = "N_TURNS", turns = 1, sourceType = "OTHER", stacking = "aomJapShotDone" } })
	end
end

return Script
