-- Creative specialties of Takamagahara heroes (S6): the BATTLE_EVENT_TRIGGER aomJapHeroSpec on the hero is passed to the whole army, one per stack; mode picks the specialty. Modelled on Shenzhou aomChiHeroSpec.
--   yoshitsune   Eight-Boat Leap:  our fastest melee stack counts as flying on round 1 (passes over obstacles and units)
--   benkei       Standing Death:   the first time our stack with the most total health at the start dies, it stands up again with 1 unit and fights on (once per battle)
--   yoichi       The Fan Target:   at the start, one arrow at the enemy stack with the most total health, damage = 15 × hero level (ignores defense)
--   tadayuki     Shikigami:        at the start, summons a stack of paper shikigami (Jorogumo, count = hero level ÷ 2, at least 1, gone after the battle)
--   himiko       Way of Spirits:   for the first 2 rounds our whole army is immune to mind spells
--   takeru       Kusanagi:         at the start, the Kusanagi sweeps the enemy stack with the most total health and the enemy one hex behind it, damage = 10 × hero level, and sets them burning for 2 turns (2 × hero level per turn)
--   ototachibana Into the Sea:     when our first stack dies, our other stacks recover 20% health and get Morale +1 (this battle)
--   urashima     Tamatebako:       at the start, the enemy stack with the most total health gets Attack and Defense -3 and Speed -2 for three rounds
-- Hero level is read from AOM_JAP_HEROLV (TIMES_HERO_LEVEL on the hero). Once-per-battle effects are done only by our side's "leader" (G.leader).
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SHIKI = "aom-takamagahara:aomJapJorogumo"
local function lv(unit) return math.max(1, unit:getBonusesValue({ type = "AOM_JAP_HEROLV" })) end
local function foes(battle, unit)
	return battle:getUnitsIf(function(v) return G.foe(battle, unit, v) and not v:isTurret() end)
end
local function mine(battle, unit)
	return battle:getUnitsIf(function(v) return v:isAlive() and not v:isGhost() and not v:isTurret() and not battle:isHostile(unit, v)
		and not v:hasBonuses({ type = "SIEGE_WEAPON" }) end)
end
local function strongest(list)
	local t, hp = nil, -1
	for _, v in ipairs(list) do if v:getAvailableHealth() > hp then t, hp = v, v:getAvailableHealth() end end
	return t
end
local function speed(v) return v:getBonusesValue({ type = "STACKS_SPEED" }) end

function Script:onBattleStart(server, battle, unit)
	if not unit:isAlive() then return end
	local m = self.mode
	if m == "yoshitsune" then
		local best = nil
		for _, v in ipairs(mine(battle, unit)) do
			if not v:hasBonuses({ type = "SHOOTER" }) and (best == nil or speed(v) > speed(best) or (speed(v) == speed(best) and v:unitID() < best:unitID())) then best = v end
		end
		if best ~= nil and best:unitID() == unit:unitID() and not unit:hasBonuses({ type = "FLYING" }) then
			G.add(server, battle, unit, { type = "FLYING", val = 0, turns = 1, tag = "aomJapYoshitsune" })
			G.log(server, battle, 20, { G.name(unit) }, {})
		end
	elseif m == "benkei" then
		local best = strongest(mine(battle, unit))
		if best ~= nil and best:unitID() == unit:unitID() then
			G.add(server, battle, unit, { type = "AOM_JAP_BENKEI", val = 1, hidden = true })
			G.add(server, battle, unit, { type = "AOM_JAP_SHOW_BENKEI", val = 1, tag = "aomJapShowBenkei" })      -- 828: show which stack will rise with Standing Death
			G.log(server, battle, 27, { G.name(unit) }, {})
		end
	elseif m == "himiko" then
		G.add(server, battle, unit, { type = "MIND_IMMUNITY", val = 0, turns = 2, tag = "aomJapHimiko" })
		if G.leader(battle, unit) then G.log(server, battle, 28, {}, {}) end      -- 828: there was no hint before
	end
	if not G.leader(battle, unit) then return end
	if m == "yoichi" then
		local t = strongest(foes(battle, unit))
		if t == nil then return end
		G.anim(server, battle, { t }, G.FX.aim, true)
		local tname = G.name(t)      -- 2026-12-13 (QA14): take the name before the damage
		local d = G.hurt(server, battle, { { u = t, hp = 15 * lv(unit) } })
		server:refreshBattleUnits(battle)
		G.log(server, battle, 21, { tname }, { d })
	elseif m == "takeru" then
		local t = strongest(foes(battle, unit))
		if t == nil then return end
		local hits, seen = { t }, { [t:unitID()] = true }
		for _, v in ipairs(G.around(battle, t, function(v) return G.foe(battle, unit, v) and not v:isInvincible() end)) do
			if not seen[v:unitID()] and #hits < 2 then hits[#hits + 1] = v; seen[v:unitID()] = true end
		end
		local list = {}
		for _, v in ipairs(hits) do list[#list + 1] = { u = v, hp = 10 * lv(unit) } end
		G.anim(server, battle, hits, G.FX.fire, true)
		local d = G.hurt(server, battle, list)
		for _, v in ipairs(hits) do if v:isAlive() then G.ignite(server, battle, v, 2 * lv(unit), 2) end end
		server:refreshBattleUnits(battle)
		G.log(server, battle, 22, {}, { #hits, d })
	elseif m == "urashima" then
		local t = strongest(foes(battle, unit))
		if t == nil then return end
		G.add(server, battle, t, { type = "PRIMARY_SKILL", subtype = "primarySkill.attack", val = -3, turns = 4, tag = "aomJapUrashima" })
		G.add(server, battle, t, { type = "PRIMARY_SKILL", subtype = "primarySkill.defence", val = -3, turns = 4, tag = "aomJapUrashima" })
		G.add(server, battle, t, { type = "STACKS_SPEED", val = -2, turns = 4, tag = "aomJapUrashima" })
		G.add(server, battle, t, { type = "AOM_JAP_AGED", val = 3, turns = 4 })
		G.tint(server, battle, t, "aged")      -- 832: tint the whole stack when hit
		G.anim(server, battle, { t }, G.FX.hit, true)
		server:refreshBattleUnits(battle)
		G.log(server, battle, 23, { G.name(t) }, {})
	elseif m == "tadayuki" then
		local c = LIBRARY:getCreatureByName(SHIKI)
		if c == nil then return end
		local pos = battle:getAvailableHex(c, unit:getSide())
		if not pos or not pos:isValid() then return end
		local n = math.max(1, math.floor(lv(unit) / 2))
		server:addUnit(battle, { count = n, type = c, side = unit:getSide(), position = pos, summoned = true })
		local u = battle:getUnitByPos(pos, true)
		if u then G.anim(server, battle, { u }, G.FX.revive, true) end
		server:refreshBattleUnits(battle)
		G.log(server, battle, 24, {}, { n })
	end
end

local PENDING = {}
function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	if unit:isAlive() or unit:isClone() then return end
	local m = self.mode
	if m == "benkei" and unit:hasBonuses({ type = "AOM_JAP_BENKEI" }) and not unit:hasBonuses({ type = "AOM_JAP_BENKEI_USED" }) then
		PENDING[unit:unitID()] = "benkei"
	elseif m == "ototachibana" and not unit:copy():isSummoned() then
		PENDING[unit:unitID()] = "oto"
	end
end
function Script:onActionFinished(server, battle, unit, other)
	local p = PENDING[unit:unitID()]
	if p == nil then return end
	PENDING[unit:unitID()] = nil
	if p == "benkei" then
		if unit:isAlive() or battle:getUnitByPos(unit:getPosition(), true) ~= nil then return end
		server:healUnit(battle, unit, unit:getMaxHealth(), ENUM.HealLevel.resurrect, ENUM.HealPower.oneBattle)
		local u = battle:getUnitByID(unit:unitID())
		if u and u:isAlive() then
			G.add(server, battle, u, { type = "AOM_JAP_BENKEI_USED", val = 1, hidden = true })
			G.dropTag(server, battle, u, "aomJapShowBenkei")
			G.anim(server, battle, { u }, G.FX.revive, true)
			server:refreshBattleUnits(battle)
			G.log(server, battle, 25, { G.name(u) }, {})
		end
	elseif p == "oto" then
		local side = unit:getSide()
		local done = battle:getUnitsIf(function(v) return v:getSide() == side and v:hasBonuses({ type = "AOM_JAP_OTO" }) end)
		if #done > 0 then return end
		local mine_ = battle:getUnitsIf(function(v) return v:isAlive() and not v:isGhost() and not v:isTurret() and v:getSide() == side end)
		local total = 0
		for _, v in ipairs(mine_) do
			G.add(server, battle, v, { type = "AOM_JAP_OTO", val = 1, hidden = true })
			G.add(server, battle, v, { type = "MORALE", val = 1, tag = "aomJapOto" })
			local miss = v:getBaseAmount() * v:getMaxHealth() - v:getAvailableHealth()
			local hp = math.min(miss, math.floor(v:getBaseAmount() * v:getMaxHealth() * 0.2))
			if hp > 0 then total = total + (server:healUnit(battle, v, hp, ENUM.HealLevel.heal, ENUM.HealPower.permanent) or 0) end      -- 2026-12-13 (QA14): add up the amount actually restored (heal only tops up the first unit)
		end
		G.anim(server, battle, mine_, G.FX.revive, true)
		server:refreshBattleUnits(battle)
		G.log(server, battle, 26, {}, { #mine_, total })
	end
end
return Script
