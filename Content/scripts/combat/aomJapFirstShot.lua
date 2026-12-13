-- First Arrow (Yumi Archer, Shigeto Archer): the first shot of each battle deals +val% damage.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local ST, USED = "aomJapFirstShot", "AOM_JAP_SHOT_USED"
function Script:onBeforeAttack(server, battle, unit, other, payload)
	if not unit:isAlive() or not payload or not payload.ranged or payload.isCounter or unit:hasBonuses({ type = USED }) then return end
	G.add(server, battle, unit, { type = USED, val = 1, hidden = true })
	G.add(server, battle, unit, { type = "GENERAL_DAMAGE_PREMY", val = self.val or 50, turns = 1, tag = ST, hidden = true })
	G.log(server, battle, 1, { G.name(unit) }, { self.val or 50 })
end
function Script:onAfterAttack(server, battle, unit)
	G.dropTag(server, battle, unit, ST)
end
return Script
