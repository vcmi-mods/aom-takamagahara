-- Burning Envy (all three Asura forms): at the start of each turn, throws one fireball at each of the `balls` nearest enemy stacks (no repeats), each dealing val × stack size fire damage.
-- Fire-immune units take no damage (and are not picked).
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() or unit:hasBonuses({ type = "NOT_ACTIVE" }) then return end
	local foes = battle:getUnitsIf(function(v) return G.foe(battle, unit, v) and not v:isTurret() and not v:isInvincible() and not G.immune(v, "fire") end)
	if #foes == 0 then return end
	table.sort(foes, function(a, b)
		local da, db = G.dist(unit, a), G.dist(unit, b)
		if da ~= db then return da < db end
		return a:unitID() < b:unitID()
	end)
	local hp, list, us = math.max(1, (self.val or 10) * unit:getCount()), {}, {}
	for i = 1, math.min(self.balls or 1, #foes) do list[#list + 1] = { u = foes[i], hp = hp }; us[#us + 1] = foes[i] end
	G.anim(server, battle, us, G.FX.fireball, true)
	local total = G.hurt(server, battle, list)
	if G.real(server) then      -- 2026-12-13 (QA14): no refresh and no battle log during AI simulation
		server:refreshBattleUnits(battle)
		if total > 0 then G.log(server, battle, 9, { G.name(unit) }, { #us, total }) end
	end
end
return Script
