-- Burning, bleeding (attached by G.ignite / G.bleed, hidden): val damage at the start of each turn; the bonus removes itself when its turns run out.
-- mode = "bleed" (Kamaitachi Trio's Blade Whirl, Tsuchigumo's Binding Silk): no school immunity, non-living units do not bleed; otherwise it is fire, and fire-immune units do not burn.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or unit:isGhost() then return end
	local bleed = self.mode == "bleed"
	if bleed and not unit:isLiving() then return end
	if not bleed and G.immune(unit, "fire") then return end
	local hp = self.val or 0
	if hp <= 0 then return end
	G.anim(server, battle, { unit }, bleed and G.FX.bleed or G.FX.fire, true)
	local name = G.name(unit)      -- 2026-12-13 (QA14): take the name before the damage (singular or plural by the count before the damage)
	local d = G.hurt(server, battle, { { u = unit, hp = hp } })
	if G.real(server) then      -- 2026-12-13 (QA14): no refresh and no battle log during AI simulation
		server:refreshBattleUnits(battle)
		if d > 0 then G.log(server, battle, bleed and 6 or 5, { name }, { d }) end
	end
end
return Script
