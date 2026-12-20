-- Casting effect of the Night Parade of Demons (special spell of the Scroll of the Night Parade, round 853): rewritten from Atlantis spells/aomReturn.lua.
-- Full-screen animation → two different stacks of outside yokai arrive at once → record the budget on our stacks and attach the per-turn resolution (combat/aomJapHyakki.lua).
-- Total health per stack = power × power of this level (10/10/12/15, the same formula as core summoning, so Sorcery etc. apply); ×1.5 in the new moon phase.
-- Only Takamagahara heroes (our stacks carry AOM_JAP_GODN) can cast it; once per battle per side (AOM_JAP_HYAKKI_USED).
local Base = require("spells/summon")
local L = require("aom-takamagahara:lib/aomJapHyakkiLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:applicableGeneral(mechanics, problem)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	if L.sideMax(battle, side, "AOM_JAP_GODN") <= 0 or L.sideMax(battle, side, L.USED) > 0 then
		problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
		return false
	end
	return true
end

function Script:applicableTarget(mechanics, problem, target) return true end

function Script:transformTarget(mechanics, aimPoint, spellTarget)
	if #aimPoint > 0 then return { aimPoint[1] } end
	return spellTarget
end

function Script:apply(mechanics, server, target)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local budget = math.floor(self:summonedEffectValue(mechanics))
	if budget <= 0 then return end
	local real = L.real(server)
	-- AI simulation (describeChanges false) only sees the moment of casting: report one stack as 4 stacks × 1.5, standing for the two more turns of arrivals (checklist section 11); changes in simulations do not carry over to the real battle
	if not real then
		L.drop(server, battle, side, budget * 6, L.ROUNDS, 0)
		return
	end
	local moon = L.newMoon(battle, side)
	if moon then budget = math.floor(budget * 1.5) end
	for _, u in ipairs(L.own(battle, side, false)) do
		L.setValue(server, battle, u, L.USED, 1)
		if u:isAlive() and not u:isGhost() then
			L.setValue(server, battle, u, L.BUDGET, budget)
			L.setValue(server, battle, u, L.SEEN, 0)
			L.setValue(server, battle, u, L.TICK, 0)
			if not u:hasBonuses({ type = "BATTLE_EVENT_TRIGGER" }) or u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomJapHyakki" end):size() == 0 then
				server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapHyakki", val = 1, hidden = true, stacking = "aomJapHyakki",
					sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle }, false)
			end
		end
	end
	if moon then require("aom-takamagahara:combat/aomJapLib").log(server, battle, 101, {}, {}) end
	require("aom-takamagahara:combat/aomJapLib").screenOnce(server, battle, side, L.SCREEN)
	L.drop(server, battle, side, budget, L.ROUNDS, 0)
	L.drop(server, battle, side, budget, L.ROUNDS, 0)
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
function Script:describeTargetStep(mechanics, partialTarget, hoveredHex)
	return nil
end

return Script
