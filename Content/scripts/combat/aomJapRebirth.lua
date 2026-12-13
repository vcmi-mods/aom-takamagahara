-- Return from Yomi (all three Shinigami forms): when the stack dies, it revives once with start count × val% (at least 1).
--   Shinigami: the stack revives in place (for this battle); mode = "vengeful" (Revenant Shinigami): revives as a Vengeful Shinigami (summoned, gone after the battle).
-- As Egyptian aomEgyRevive: on death only record it, revive after this action ends (adding units in the middle of an attack crashes the mobile version). Clones and summoned units do not revive.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local USED, VENGE = "AOM_JAP_REBORN", "aom-takamagahara:aomJapShinigamiVengeful"
local PENDING = {}
function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	if unit:isAlive() or unit:isClone() or unit:copy():isSummoned() or unit:hasBonuses({ type = USED }) then return end
	local wax = unit:getBonusesValue({ type = "AOM_JAP_MOON_WAX" })      -- Tsukuyomi's waxing moon: revived count +50%
	PENDING[unit:unitID()] = { count = math.max(1, math.floor(unit:getBaseAmount() * (self.val or 50) * (100 + wax) / 10000)), side = unit:getSide() }
end
function Script:onActionFinished(server, battle, unit, other)
	local p = PENDING[unit:unitID()]
	if p == nil then return end
	PENDING[unit:unitID()] = nil
	if unit:isAlive() then return end
	local u = nil
	if self.mode == "vengeful" then
		local c = LIBRARY:getCreatureByName(VENGE)
		if c == nil then return end
		local pos = battle:getAvailableHex(c, p.side)
		if not pos or not pos:isValid() then return end
		server:addUnit(battle, { count = p.count, type = c, side = p.side, position = pos, summoned = true })
		u = battle:getUnitByPos(pos, true)
	else
		local pos = unit:getPosition()
		if battle:getUnitByPos(pos, true) ~= nil then return end      -- Another stack stands on the corpse: cannot revive
		server:healUnit(battle, unit, p.count * unit:getMaxHealth(), ENUM.HealLevel.resurrect, ENUM.HealPower.oneBattle)
		u = battle:getUnitByID(unit:unitID())
	end
	if u == nil or not u:isAlive() then return end
	G.add(server, battle, u, { type = USED, val = 1, hidden = true })
	G.anim(server, battle, { u }, G.FX.revive, true)
	server:refreshBattleUnits(battle)
	G.log(server, battle, 7, { G.name(u) }, { u:getCount() })
end
return Script
