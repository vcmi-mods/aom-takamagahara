-- Eight Heads (all three Yamata no Orochi forms): 8 heads at full health. One head is lost for each eighth of stack health lost: each lost head is Attack -1; retaliations per turn = number of heads (engine retaliations + extra retaliations).
-- Recomputed from current health at the start of each turn, after being hit and after resurrection (AOM_JAP_HEADS shows the head count). base = the form's own extra retaliations (+1 for Koshi Orochi, S2).
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local ST = "aomJapHeads"
local function heads(unit)
	local full = unit:getBaseAmount() * unit:getMaxHealth()
	if full <= 0 then return 8 end
	return math.max(1, math.min(8, math.ceil(unit:getAvailableHealth() * 8 / full)))
end
local function update(server, battle, unit, base)
	if not unit:isAlive() then return end
	local n = heads(unit)
	if unit:getBonusesValue({ type = "AOM_JAP_HEADS" }) == n and unit:hasBonuses({ type = "AOM_JAP_HEADS" }) then return end
	G.dropTag(server, battle, unit, ST)
	G.add(server, battle, unit, { type = "AOM_JAP_HEADS", val = n, tag = ST })
	local extra = n - 1 - (base or 0)
	if extra > 0 then G.add(server, battle, unit, { type = "ADDITIONAL_RETALIATION", val = extra, tag = ST, hidden = true }) end
	if n < 8 then G.add(server, battle, unit, { type = "PRIMARY_SKILL", subtype = "primarySkill.attack", val = n - 8, tag = ST, hidden = true }) end
end
function Script:onBattleStart(server, battle, unit) update(server, battle, unit, self.base) end
function Script:onRoundStart(server, battle, unit) update(server, battle, unit, self.base) end
function Script:onAfterAttacked(server, battle, unit) update(server, battle, unit, self.base) end
function Script:onSpellHit(server, battle, unit) update(server, battle, unit, self.base) end
return Script
