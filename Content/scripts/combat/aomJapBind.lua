-- Binding Silk (all three Jorogumo forms): after an active attack hits, val% chance to bind the target; it cannot move until the end of its next turn (it can still attack adjacent enemies and retaliate).
-- bleed (Tsuchigumo): bound targets also bleed, taking bleed × stack size damage at the start of each turn (the bleed of aomJapBurn).
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not G.first(payload) or not unit:isAlive() then return end
	local t = payload.targets[1]
	local u = t and t.unit
	if not G.foe(battle, unit, u) or (t.damage or 0) <= 0 or u:isInvincible() or u:isTurret() or u:hasBonuses({ type = "SIEGE_WEAPON" }) then return end
	if not server:rollAbility(battle, unit, G.chance(unit, self.val or 25)) then return end
	G.dropTag(server, battle, u, "aomJapBind")
	G.add(server, battle, u, { type = "BIND_EFFECT", val = 0, turns = 2, tag = "aomJapBind", hidden = true })
	G.add(server, battle, u, { type = "AOM_JAP_BOUND", val = 1, turns = 2, tag = "aomJapBind" })
	local bl = (self.bleed or 0) * unit:getCount()
	if bl > 0 then G.bleed(server, battle, u, bl, 1) end
	G.anim(server, battle, { u }, G.FX.web, true)
	server:refreshBattleUnits(battle)
	G.log(server, battle, 2, { G.name(u) }, {})
end
return Script
