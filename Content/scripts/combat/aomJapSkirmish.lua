local Base = require("battleEvent/battleEvent")
local P = require("aom-takamagahara:lib/kadAiProxy")      -- Precise bonus removal (checklist: does not also remove other markers of the same eight fields)
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

--- Turn marker of Yabusame (Yabusame Rider's Shoot and Move): when Shoot and Move is done, AOM_JAP_SHOT_DONE is attached (value 1, until the end of the turn).
--- moved on when an action ends: value 1 -> 2 (waiting for the remaining step); value 2 -> removed (extra actions from morale afterwards are not limited).
--- if the remaining step was "wait", back to value 1; removed only when it acts again and finishes that step.
local DONE = "AOM_JAP_SHOT_DONE"

local function setVal(server, battle, unit, list, val)
	P.removeExact(server, battle, unit, list)
	server:addUnitBonus(battle, unit, { type = DONE, val = val, duration = ENUM.BonusDuration.nTurns, turns = 1,
		sourceType = ENUM.BonusSource.other, stacking = "aomJapShotDone", hidden = true }, true)
end

function Script:onWait(server, battle, unit, other, payload)
	if not unit:isAlive() then return end
	local list = unit:getBonuses({ type = DONE })
	if list:size() > 0 then setVal(server, battle, unit, list, 1) end
end

function Script:onActionFinished(server, battle, unit, other, payload)
	if other == nil or other:unitID() ~= unit:unitID() or not unit:isAlive() then return end
	local list = unit:getBonuses({ type = DONE })
	if list:size() == 0 then return end
	if list:totalValue() <= 1 then setVal(server, battle, unit, list, 2) else P.removeExact(server, battle, unit, list) end
end

return Script
