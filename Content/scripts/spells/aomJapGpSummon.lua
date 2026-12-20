-- Summons of the Shenzhou god powers (adapted from the Egyptian aomEgySummon): core summon plus four things
--   "leave": n   summoned stacks leave after n turns (clay figures crumble; combat/aomJapGpLeave), one more turn with main god affinity
--   "lost": 0.5  when a friendly stack (not summons) has already been wiped out in this battle, summon this share more (Moulding Clay: half more)
--   "extraType": bonus type  the value of this hidden bonus on our side is added to the count (Wrath of Yinglong: Heaven-Human Resonance + Air Magic summon 1 more)
--   "div": n     count = power / n + level value (Plague of the Fei 2, Wrath of Yinglong 8), specialty included
--   "animation": animation  an appearing animation played on the summoned stack
--   "once": bonus type  attached once used by our side, so it can be cast only once per battle (Descent of the Heavenly Grandson, S11; as Shenzhou aomChiGpSummon)
--   "screen": name  play a full-screen animation first (aom/jap/fx/scr<name>, 826: Descent of the Heavenly Grandson)
local Base = require("spells/summon")
local Sac = require("spells/aomJapGpCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function wiped(battle, side)
	return #battle:getUnitsIf(function(u) return u:getSide() == side and not u:isAlive() and not u:isGhost() and not u:isTurret()
		and not u:copy():isSummoned() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) end) > 0
end

function Script:applicableGeneral(mechanics, problem)
	if self.once then
		local side = mechanics:getCasterSide()
		if #mechanics:getBattle():getUnitsIf(function(u) return u:getSide() == side and u:hasBonuses({ type = self.once }) end) > 0 then
			problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget) return false
		end
	end
	if Base.applicableGeneral then return Base.applicableGeneral(self, mechanics, problem) end
	return true
end

function Script:summonedCreatureAmount(mechanics)
	local n
	if self.div then n = mechanics:applySpecificSpellBonus(mechanics:getEffectValue() + math.floor(mechanics:getEffectPower() / self.div))
	else n = Base.summonedCreatureAmount(self, mechanics) end
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	if self.lost and wiped(battle, side) then n = math.floor(n * (1 + self.lost)) end
	if self.extraType then n = n + Sac.sideMax(battle, side, self.extraType) end
	n = math.floor(n * Sac.boost(mechanics))
	return math.max(1, n)
end

local function mine(self, mechanics)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local key = LIBRARY:getCreatureByName(self.id):getJsonKey()
	return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:getCreature():getJsonKey() == key end)
end

function Script:apply(mechanics, server, target)
	if self.screen and Sac.real(server) then require("aom-takamagahara:combat/aomJapLib").screenOnce(server, mechanics:getBattle(), mechanics:getCasterSide(), self.screen) end
	if self.once and Sac.real(server) then
		local side = mechanics:getCasterSide()
		for _, u in ipairs(mechanics:getBattle():getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isGhost() end)) do
			server:addUnitBonus(mechanics:getBattle(), u, { type = self.once, val = 1, hidden = true, sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber,
				duration = ENUM.BonusDuration.oneBattle }, false)
		end
	end
	-- The summon's own entrance animation (group 30, aomJapLib.birth): when this unit is not on the field yet, play it on its empty hex before summoning
	local born = false
	if Sac.real(server) and #mine(self, mechanics) == 0 then
		local c = LIBRARY:getCreatureByName(self.id)
		local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
		local pos = c and battle:getAvailableHex(c, side, nil)
		if pos and pos:isValid() then born = require("aom-takamagahara:combat/aomJapLib").birth(server, battle, c, side, pos) end
	end
	Base.apply(self, mechanics, server, target)
	if not Sac.real(server) then return end
	Sac.advance(mechanics, server, function() Base.apply(self, mechanics, server, target) end)
	local battle = mechanics:getBattle()
	local list = mine(self, mechanics)
	if self.leave then
		local left = self.leave + Sac.extra(self, mechanics)
		for _, u in ipairs(list) do
			if not u:hasBonuses({ type = "AOM_JAP_GP_LEAVE" }) then      -- only the newly summoned ones
				server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapGpLeave", val = 1, hidden = true, stacking = "aomJapGpLeave",
					sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle, addInfo = { left = left } }, false)
				server:addUnitBonus(battle, u, { type = "AOM_JAP_GP_LEAVE", val = left, sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber,
					duration = ENUM.BonusDuration.oneBattle, stacking = "aomJapGpLeaveMark" }, false)
			end
		end
	end
	if self.animation and #list > 0 and not born then
		local fx = {}
		for _, u in ipairs(list) do fx[#fx + 1] = { unit = u } end
		server:showBattleAnimation(battle, fx, self.animation, "", 1.0, true)
		server:refreshBattleUnits(battle)
	end
end


--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
function Script:describeTargetStep(mechanics, partialTarget, hoveredHex)
	return nil
end

return Script
