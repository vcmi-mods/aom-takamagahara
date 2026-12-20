-- Stacks summoned by god powers leave by rounds (the clay men of Moulding Clay crumble): after addInfo.left rounds the whole stack is removed at that round start.
-- The turns left are shown on the visible AOM_JAP_GP_LEAVE.
local Base = require("battleEvent/battleEvent")
local Sac = require("spells/aomJapGpCommon")
local P = require("aom-takamagahara:lib/kadAiProxy")      -- Precise bonus removal (checklist: does not also remove other markers of the same eight fields)
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local left = (self.left or 1) - 1
	local old = unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomJapGpLeave" end)
	local mark = unit:getBonuses({ type = "AOM_JAP_GP_LEAVE" })
	if old:size() > 0 then P.removeExact(server, battle, unit, old) end
	if mark:size() > 0 then P.removeExact(server, battle, unit, mark) end
	if left <= 0 then
		local name = unit:getCreature():getNameTextID(unit:getCount())
		if Sac.real(server) then server:showBattleAnimation(battle, { { unit = unit } }, "aom/jap/fx/stLeave.json", "", 1.0, false) end
		server:removeUnit(battle, unit)
		if Sac.real(server) then Sac.log(server, battle, 45, { name }, {}) end
		return
	end
	server:addUnitBonus(battle, unit, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapGpLeave", val = 1, hidden = true, stacking = "aomJapGpLeave",
		sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle, addInfo = { left = left } }, false)
	server:addUnitBonus(battle, unit, { type = "AOM_JAP_GP_LEAVE", val = left, sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber,
		duration = ENUM.BonusDuration.oneBattle, stacking = "aomJapGpLeaveMark" }, false)
end
return Script
