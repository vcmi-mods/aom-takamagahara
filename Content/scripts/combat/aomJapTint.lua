-- 832 end of the hit tint (see aomJapLib.tint): tinted stacks carry this hidden script; at the start of each turn it checks whether the effect is still there, and if not removes the tint marker (the colour fades).
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function speedTag(u, tags)
	return u:getBonuses({ type = "STACKS_SPEED" }):filter(function(b) return tags[b:getStacking()] == true end):size() > 0
end
local STILL = {
	AOM_JAP_TINT_STUN = function(u) return u:hasBonuses({ type = "NOT_ACTIVE" }) end,
	AOM_JAP_TINT_TERROR = function(u) return u:hasBonuses({ type = "NOT_ACTIVE" }) end,
	AOM_JAP_TINT_AGED = function(u) return u:hasBonuses({ type = "AOM_JAP_AGED" }) end,
	AOM_JAP_TINT_DRUNK = function(u) return u:hasBonuses({ type = "AOM_JAP_DRUNK" }) or u:hasBonuses({ type = "AOM_JAP_YAMATA_DRUNK" }) or u:hasBonuses({ type = "NOT_ACTIVE" }) end,      -- 837 also counts the drunkenness of Slaying the Orochi
	AOM_JAP_TINT_SWAMP = function(u) return speedTag(u, { aomJapGpSwamp = true, aomJapInariUlt = true }) end,
}
local function sweep(server, battle, unit)
	if not unit:isAlive() or not G.real(server) then return end
	local left = 0
	for t, still in pairs(STILL) do
		if unit:hasBonuses({ type = t }) then
			if still(unit) then left = left + 1 else G.drop(server, battle, unit, t) end
		end
	end
	if left == 0 then G.dropTag(server, battle, unit, "aomJapTint") end
end
function Script:onRoundStart(server, battle, unit) sweep(server, battle, unit) end
-- dispelled or cured in between: the tint goes at the end of that action, not at the next round
function Script:onActionFinished(server, battle, unit) sweep(server, battle, unit) end
return Script
