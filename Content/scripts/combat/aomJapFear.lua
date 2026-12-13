-- Terrifying Roar (Vengeful Shinigami): after a ranged hit, val% chance to terrify the target, which loses its next turn (cannot act or retaliate). Undead and mindless units are unaffected.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not G.first(payload) or not payload.ranged or not unit:isAlive() then return end
	local t = payload.targets[1]
	local u = t and t.unit
	if not G.foe(battle, unit, u) or (t.damage or 0) <= 0 or u:isInvincible() or u:hasBonuses({ type = "MIND_IMMUNITY" }) or u:hasBonuses({ type = "SIEGE_WEAPON" }) then return end
	if not server:rollAbility(battle, unit, G.chance(unit, self.val or 20)) then return end
	G.stun(server, battle, u, 1 + (unit:getBonusesValue({ type = "AOM_JAP_MOON_WANE" }) > 0 and 1 or 0), "AOM_JAP_TERROR")      -- Tsukuyomi, waning moon: one more turn of fear
	G.anim(server, battle, { u }, G.FX.terror, true)
	server:refreshBattleUnits(battle)
	G.log(server, battle, 8, { G.name(u) }, {})
end
return Script
