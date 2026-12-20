-- Status effects of Takamagahara god powers (S7, as Shenzhou aomChiGpTimed): core timed plus a few extras
--   "cap": {name: max}  the value from powerVal does not exceed the cap (Sun Shield: damage reduction at most 90%)
--   "heal": multiplier  on cast, heals affected friendly stacks by spell value × multiplier (Sun Shield)
--   patron affinity: if the caster's major god is in "gods", it lasts "extraTurns" (default 1) rounds longer
--   "powerVal": {name: multiplier} sets the val of these bonuses to the spell value (Spell Power x power + levelPower, specialties included) x multiplier (Earth Monster's spit damage, Butterfly Purge's cap)
--   "hpCap": multiplier  picks targets by total health from smallest up, total not exceeding spell value x multiplier (Earth Monster)
--   "mass": "own" / "enemy" affects a whole side (ignores the clicked hex), "filter" picks stacks (aomJapGpCommon.passes: human = human units, ground = non-flying)
--   "second": true  single-target casts also hit another friendly stack (the one with most total health) (Vanish at Expert: two stacks)
--   "trialRatio": in the AI trial no bonus is applied; instead each affected enemy stack reports damage equal to remaining total health x trialRatio (S12: the sleep of Coyote Lullaby made BattleAI re-evaluate the whole turn order,
--     its score outweighed everything, and with a full spell book it was cast 20 times out of 32; same as the Norse Fimbulwinter)
--   "screen": name  play a full-screen animation first (aom/jap/fx/scr<name>, 827: Spear of Kuniumi)
--   "trialSelfVeto": in the AI trial affected own stacks report damage of remaining total health x this ratio (the cost of the whole stack dying after 3 rounds), so the AI will not cast it lightly (Blood Pact: the stack dies after 3 rounds, which the value does not show, and the AI always cast it on its strongest troops)
local Base = require("spells/timed")
local Sac = require("spells/aomJapGpCommon")
local P = require("lib/kadAiProxy")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:convertBonuses(mechanics)
	local out = Base.convertBonuses(self, mechanics)
	local boost = 0
	local extra = Sac.favoured(self, mechanics) and (self.extraTurns or 1) or 0
	local pv = nil
	if self.powerVal then pv = mechanics:applySpecificSpellBonus(mechanics:getEffectValue()) end
	for name, nb in pairs(out) do
		if pv and self.powerVal[name] then nb.val = math.max(1, math.floor(pv * Sac.boost(mechanics) * self.powerVal[name])) end
		if self.cap and self.cap[name] and nb.val and nb.val > self.cap[name] then nb.val = self.cap[name] end
		if boost > 0 and not self.noScale and nb.val and nb.val ~= 0 then
			local v = nb.val * (100 + boost) / 100
			nb.val = v >= 0 and math.floor(v + 0.5) or -math.floor(-v + 0.5)
		end
		if extra > 0 and nb.turns and nb.turns > 0 then nb.turns = nb.turns + extra end
		if extra > 0 and nb.addInfo and nb.addInfo.left then      -- Blood Pact: the rounds are kept in the battle script
			local ai = {}
			for k, v in pairs(nb.addInfo) do ai[k] = v end
			ai.left = ai.left + extra; nb.addInfo = ai
		end
	end
	return out
end

function Script:apply(mechanics, server, target)
	if self.screen and Sac.real(server) then require("aom-takamagahara:combat/aomJapLib").screenOnce(server, mechanics:getBattle(), mechanics:getCasterSide(), self.screen) end
	if (self.trialRatio or self.trialSelfVeto) and P.trial(server) then
		local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
		for _, dest in ipairs(target) do
			local u = dest.unit
			if u and u:isAlive() then
				if self.trialSelfVeto and u:getSide() == side then P.damage(server, battle, u, u:getAvailableHealth() * self.trialSelfVeto) end
				if self.trialRatio and u:getSide() ~= side then P.damage(server, battle, u, u:getAvailableHealth() * self.trialRatio) end
			end
		end
		if self.trialRatio then return end
	end
	if self.second and #target == 1 and target[1].unit then
		local t, best = target[1].unit, nil
		for _, u in ipairs(mechanics:getBattle():getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() == t:getSide() and u:unitID() ~= t:unitID()
			and Sac.passes(self.filter, u) and self:isValidTarget(mechanics, u) and self:isReceptive(mechanics, u) end)) do
			if best == nil or u:getAvailableHealth() > best:getAvailableHealth() then best = u end
		end
		if best then target = { target[1], { unit = best, hex = best:getPosition() } } end
	end
	if self.hpCap then
		local cap = mechanics:applySpecificSpellBonus(mechanics:getEffectValue()) * self.hpCap
		local list = {}
		for _, d in ipairs(target) do if d.unit and d.unit:isAlive() then list[#list + 1] = d end end
		table.sort(list, function(a, b) return a.unit:getAvailableHealth() < b.unit:getAvailableHealth() end)
		local kept, sum = {}, 0
		for _, d in ipairs(list) do
			local h = d.unit:getAvailableHealth()
			if sum + h <= cap then kept[#kept + 1] = d sum = sum + h end
		end
		target = kept
	end
	Base.apply(self, mechanics, server, target)
	if self.heal and Sac.real(server) then
		local hv = math.floor(mechanics:applySpecificSpellBonus(mechanics:getEffectValue()) * Sac.boost(mechanics) * self.heal)
		local battle = mechanics:getBattle()
		for _, d in ipairs(target) do
			local u = d.unit
			if u and u:isAlive() and u:getSide() == mechanics:getCasterSide() and hv > 0 and u:getAvailableHealth() < u:getTotalHealth() then
				server:healUnit(battle, u, hv, ENUM.HealLevel.heal, ENUM.HealPower.permanent)
			end
		end
	end
	if not self.noAdvance then Sac.advance(mechanics, server, function() Base.apply(self, mechanics, server, target) end) end
end

function Script:isValidTarget(mechanics, unit)
	if self.filter and not Sac.passes(self.filter, unit) then return false end
	return Base.isValidTarget(self, mechanics, unit)
end

function Script:transformTarget(mechanics, aimPoint, spellTarget)
	if self.mass then return Sac.massTarget(self, mechanics, self.mass) end
	return Base.transformTarget(self, mechanics, aimPoint, spellTarget)
end

function Script:applicableGeneral(mechanics, problem)
	if self.mass then
		if #Sac.massTarget(self, mechanics, self.mass) > 0 then return true end
		problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
		return false
	end
	return Base.applicableGeneral(self, mechanics, problem)
end
function Script:applicableTarget(mechanics, problem, target)
	if self.mass then return true end
	return Base.applicableTarget(self, mechanics, problem, target)
end
function Script:adjustAffectedHexes(mechanics, hexes, spellTarget)
	if self.mass then return hexes end
	return Base.adjustAffectedHexes(self, mechanics, hexes, spellTarget)
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
--- Texts copy the engine defaults: on a unit "Cast X on Y" (core.genrltxt.27), when it cannot be cast "Select spell target" (23); on a hex "Cast X" (26); damage and healing estimates are appended as usual.
local HOVER_CURSOR = {
	["aom-takamagahara:aomJapGpShield"] = { "aomJapCursorBless", "creature" },
	["aom-takamagahara:aomJapGpMoon"] = { "aomJapCursorBless", "creature" },
	["aom-takamagahara:aomJapKuniumi"] = { "aomJapCursorPlace", "location" },
}
local baseDescribe = Script.describeTargetStep
function Script:describeTargetStep(mechanics, partialTarget, hoveredHex)
	local spell = mechanics:getSpell()
	local entry = HOVER_CURSOR[spell:getJsonKey()]
	if entry == nil or #partialTarget ~= 0 or hoveredHex == nil or not hoveredHex:isValid() or mechanics:isMassive() then
		if baseDescribe ~= nil then return baseDescribe(self, mechanics, partialTarget, hoveredHex) end
		return nil
	end
	local spellName = spell:getNameTextID()
	if entry[2] == "creature" then
		local battle = mechanics:getBattle()
		local unit = battle:getUnitByPos(hoveredHex, true) or battle:getUnitByPos(hoveredHex, false)
		local names = { spellName }
		if unit ~= nil then table.insert(names, unit:getCreature():getNameTextID(unit:getCount())) end
		return {
			cursor = entry[1],
			text = { append = { "core.genrltxt.27" }, replaceStrings = names },
			blockedText = { append = { "core.genrltxt.23" } },
			healthGainTextID = "vcmi.battleWindow.healValuePreview"
		}
	end
	return {
		cursor = entry[1],
		text = { append = { "core.genrltxt.26" }, replaceStrings = { spellName } },
		healthGainTextID = "vcmi.battleWindow.healValuePreview"
	}
end

return Script
