-- Spear Wall (Sakimori: extra damage against infantry; the Yari Samurai's extra damage against cavalry uses the engine's HATES_TRAIT JOUSTING): before attacking or retaliating, when the target is human infantry (a kad humanoid, no charge, not mounted),
-- this hit deals +val% damage. Striking first on retaliation is the engine's FIRST_STRIKE.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local ST = "aomJapSpear"
local MOUNT = nil
local function mounted(u)
	if MOUNT == nil then MOUNT = pcall(function() return u:hasBonuses({ type = "KAD_MOUNTED" }) end) end
	return u:hasBonuses({ type = "JOUSTING" }) or (MOUNT and u:hasBonuses({ type = "KAD_MOUNTED" }))
end
function Script:onBeforeAttack(server, battle, unit, other, payload)
	G.dropTag(server, battle, unit, ST)
	if not unit:isAlive() or (payload and payload.ranged) then return end
	local t = payload and payload.targets and payload.targets[1] and payload.targets[1].unit or other
	if not G.foe(battle, unit, t) or not G.human(battle, t) or mounted(t) then return end
	G.add(server, battle, unit, { type = "GENERAL_DAMAGE_PREMY", val = self.val or 30, turns = 1, tag = ST, hidden = true })
end
function Script:onAfterAttack(server, battle, unit)
	G.dropTag(server, battle, unit, ST)
end
return Script
