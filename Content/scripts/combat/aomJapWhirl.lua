-- Blade Whirl (all three Kamaitachi forms): when an active attack destroys the whole target stack, it slashes one more adjacent enemy stack (val% of this hit, picking the one with the most total health).
-- bleed (Kamaitachi Trio): enemies hit by the main blow and the whirl bleed for 2 turns, taking bleed × stack size damage at the start of each turn.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not payload or not payload.targets or payload.isCounter or not unit:isAlive() or payload.ranged then return end
	local main = payload.targets[1]
	local bl = (self.bleed or 0) * unit:getCount()
	if bl > 0 and main and main.unit and main.unit:isAlive() and (main.damage or 0) > 0 and G.foe(battle, unit, main.unit) then G.bleed(server, battle, main.unit, bl, 2) end
	if (payload.attackIndex or 0) ~= 0 then return end
	if not main or not main.unit or main.unit:isAlive() or (main.damage or 0) <= 0 then return end
	local best, bh = nil, 0
	for _, v in ipairs(G.around(battle, unit, function(v) return G.foe(battle, unit, v) and not v:isInvincible() and not v:isTurret() end)) do
		if v:getAvailableHealth() > bh then best, bh = v, v:getAvailableHealth() end
	end
	if best == nil then return end
	local hp = math.max(1, math.floor(main.damage * (self.val or 70) / 100))
	G.anim(server, battle, { best }, G.FX.whirl, true)
	local bname = G.name(best)      -- 2026-12-13 (QA14): take the name before the damage
	local d = G.hurt(server, battle, { { u = best, hp = hp } })
	if bl > 0 and best:isAlive() then G.bleed(server, battle, best, bl, 2) end
	server:refreshBattleUnits(battle)
	if d > 0 then G.log(server, battle, 3, { G.name(unit), bname }, { d }) end
end
return Script
