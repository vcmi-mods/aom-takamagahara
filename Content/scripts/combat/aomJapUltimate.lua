-- Ultimates of the eleven gods (specialties of Takamagahara heroes, S7): the BATTLE_EVENT_TRIGGER aomJapUltimate on the hero is passed to the whole army; mode picks the ultimate.
-- Heroes cannot press a button to use specialties, so ultimates fire by themselves when their moment comes, once per battle (the AI side too). Values use hero level L (AOM_JAP_HEROLV).
--   amaterasu     Ama-no-Iwato: the first time our total health drops below half of the start: clears our negative effects, heals and revives L×10 on the whole army, human units Attack and Defense +2 this battle.
--   tsukuyomi     Moonlit Night: at the start of round 3: two rounds of full moon, our stacks have a 50% chance to strike again after an active attack (the full-moon effect, stronger).
--   hachiman      Hachiman's Blessing: at the start: our ranged stacks +50% damage on round 1; summons a stack of Samurai (L÷4, at least 1, leave after the battle).
--   takemikazuchi Divine Slash: at the start of round 2: the row with the most enemy total health is split, enemies on it take L×20 damage and the survivors are stunned for one turn.
--   amenouzume    Dance at the Rock Cave: after one of our stacks first gets a negative spell: our whole army is cleansed of negative effects and gets Morale +2 for two rounds.
--   inari         Kappa Swamp: the first time an enemy enters our half (at turn start or after hitting one of ours in melee): enemy ground stacks in our half get Speed -3 for two rounds, humanoid ones take L×5 damage per turn (two turns).
--   okuninushi    Sacred Gate: after our hero casts a god power for the first time: that god power is cast once more at once (no mana; target is the enemy or friendly stack with the most health).
--   takeminakata  Hunting Shrine: at the start, summons a pack of wolves (2 per stack of ours, leave after the battle).
--   raijin        Thunder Strike: at the start of round 2: three rings of lightning centred on the densest enemy spot, enemies inside take L×6 damage and are stunned for one turn.
--   fujin         Gale Strike: the first time an enemy enters our half: a gale sweeps its whole row, enemy ground units on it take L×6 damage and are blown back 3 hexes.
--   watatsumi     Dragon Typhoon: from the start of round 3, for three rounds: a typhoon centred on the densest enemy spot grows ring by ring (radius 1, 2, 3), enemies inside take L×8 damage each turn.
--   susanoo       Slaying the Orochi (837): at the start, the living enemy stack with the most health is drunk for two rounds: cannot retaliate, Defense -max(2, L÷2); our myth units deal +25% damage to it.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function own(battle, side) return battle:getUnitsIf(function(u) return not u:isTurret() and u:getSide() == side end) end
local function get(battle, side, t)
	local v = 0
	for _, u in ipairs(own(battle, side)) do v = math.max(v, u:getBonusesValue({ type = t })) end
	return v
end
local function set(server, battle, side, t, v)
	for _, u in ipairs(own(battle, side)) do
		G.drop(server, battle, u, t)
		if v > 0 then G.add(server, battle, u, { type = t, val = v, hidden = true }) end
		if t == "AOM_JAP_UL_USED" and v > 0 then G.dropTag(server, battle, u, "aomJapShowUlt") end      -- 828: hide the "ultimate pending" cell once it fires
	end
end
-- 828 (Yu 12-12 "Gale Strike does not seem to trigger either"): at the start our whole army gets an "ultimate pending" status cell saying when this god's ultimate fires by itself; hidden after it fires
local ULT = { amaterasu = { 1, "sunShield" }, tsukuyomi = { 2, "moonFull" }, takemikazuchi = { 4, "onikiri" }, amenouzume = { 5, "purify" },
	inari = { 6, "foxfire" }, okuninushi = { 7, "ofuda" }, raijin = { 9, "storm" }, fujin = { 10, "whirl" }, watatsumi = { 11, "wave" } }
local function showUlt(server, battle, side, mode)
	local e = ULT[mode]
	if e == nil then return end
	for _, u in ipairs(own(battle, side)) do
		if u:isAlive() and not u:isGhost() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) then
			G.add(server, battle, u, { type = "AOM_JAP_SHOW_ULT", val = e[1], tag = "aomJapShowUlt", icon = "aom/jap/abicons/" .. e[2] .. ".png" })
		end
	end
end
local function L(battle, side) return math.max(1, get(battle, side, "AOM_JAP_HEROLV")) end
local function mine(battle, side) return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() == side and not u:hasBonuses({ type = "SIEGE_WEAPON" }) end) end
local function foes(battle, side) return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() ~= side and not u:hasBonuses({ type = "SIEGE_WEAPON" }) end) end
local function hexAt(battle, x, y)
	local arr = battle:getAllPossibleHexes()
	for i = 1, arr:size() do local h = arr:at(i); if h:getX() == x and h:getY() == y then return h end end
	return nil
end
local function used(battle, side) return get(battle, side, "AOM_JAP_UL_USED") > 0 end
local function fire(server, battle, side, line, strs, nums)
	set(server, battle, side, "AOM_JAP_UL_USED", 1)
	if G.real(server) then G.log(server, battle, line, strs or {}, nums or {}) end
end
local function heal(server, battle, u, v, level)
	if v > 0 and u:getAvailableHealth() < u:getTotalHealth() then server:healUnit(battle, u, v, level or ENUM.HealLevel.heal, ENUM.HealPower.permanent) return true end
	return false
end
local function enemyHalf(side, x) if side == ENUM.BattleSide.attacker then return x >= 9 else return x <= 7 end end
--- Densest enemy spot: the enemy stack with the most enemies around it (ties go to more health)
local function densest(battle, side)
	local best, bn = nil, -1
	for _, u in ipairs(foes(battle, side)) do
		local n = #G.around(battle, u, function(v) return v:isAlive() and v:getSide() == u:getSide() end)
		if n > bn or (n == bn and best and u:getAvailableHealth() > best:getAvailableHealth()) then best, bn = u, n end
	end
	return best
end
local function pushRow(server, battle, side, v, k)
	if not v:isAlive() or v:getCreature():isDoubleWide() or v:isInvincible() then return false end
	local dir = side == ENUM.BattleSide.attacker and 1 or -1
	local best, p = nil, v:getPosition()
	for s = 1, k do
		local h = hexAt(battle, p:getX() + dir * s, p:getY())
		if h == nil or not h:isAvailable() or battle:getUnitByPos(h, true) ~= nil or not battle:isAccessibleForUnit(v, h) then break end
		best = h
	end
	if best then server:moveUnit(battle, v, best, true) return true end
	return false
end
local function summon(server, battle, side, id, n)
	local c = LIBRARY:getCreatureByName(id)
	local pos = c and battle:getAvailableHex(c, side)
	if pos and pos:isValid() and n > 0 then
		server:addUnit(battle, { count = n, type = c, side = side, position = pos, summoned = true })
		return battle:getUnitByPos(pos, true)
	end
	return nil
end

-- ---------- each ultimate
local A = {}
function A.amaterasu(server, battle, side)
	local v = 10 * L(battle, side)
	local list = mine(battle, side)
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:getSide() == side and not u:isGhost() and not u:isTurret() and not u:copy():isSummoned() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) end)) do
		heal(server, battle, u, v, ENUM.HealLevel.resurrect)
	end
	if list[1] then G.spell(server, battle, list[1], "core:cure", list) end      -- remove negative effects (the dispel of expert Cure)
	for _, u in ipairs(mine(battle, side)) do
		if G.human(battle, u) then
			G.add(server, battle, u, { type = "PRIMARY_SKILL", subtype = "primarySkill.attack", val = 2, tag = "aomJapAmaUlt" })
			G.add(server, battle, u, { type = "PRIMARY_SKILL", subtype = "primarySkill.defence", val = 2, tag = "aomJapAmaUlt" })
		end
	end
	fire(server, battle, side, 80, {}, { v })
	if G.real(server) then G.anim(server, battle, mine(battle, side), "aom/jap/fx/spShield.json", true); server:refreshBattleUnits(battle) end
end
function A.tsukuyomi(server, battle, side)
	for _, u in ipairs(mine(battle, side)) do
		G.add(server, battle, u, { type = "AOM_JAP_MOON_FULL", val = 50, turns = 2, tag = "aomJapTsukUlt", hidden = true })
		G.add(server, battle, u, { type = "AOM_JAP_MOON", val = 3, turns = 2, tag = "aomJapTsukUlt" })
	end
	fire(server, battle, side, 81)
	if G.real(server) then G.anim(server, battle, mine(battle, side), "aom/jap/fx/spMoon.json", true); server:refreshBattleUnits(battle) end
end
function A.hachiman(server, battle, side)
	for _, u in ipairs(mine(battle, side)) do
		if u:hasBonuses({ type = "SHOOTER" }) then G.add(server, battle, u, { type = "PERCENTAGE_DAMAGE_BOOST", subtype = "damageTypeRanged", val = 50, turns = 1, tag = "aomJapHachiUlt" }) end
	end
	local n = math.max(1, math.floor(L(battle, side) / 4))
	local u = summon(server, battle, side, "aom-takamagahara:aomJapSamurai", n)
	fire(server, battle, side, 82, {}, { n })
	if G.real(server) then
		if u then G.anim(server, battle, { u }, "aom/jap/fx/spShogun.json", true) end
		server:refreshBattleUnits(battle)
	end
end
function A.takemikazuchi(server, battle, side)
	local rows = {}
	for _, u in ipairs(foes(battle, side)) do local y = u:getPosition():getY(); rows[y] = (rows[y] or 0) + u:getAvailableHealth() end
	local row, best = nil, -1
	for y, hp in pairs(rows) do if hp > best then row, best = y, hp end end
	if row == nil then return end
	local hit = {}
	for _, u in ipairs(foes(battle, side)) do
		local hs, on = u:getHexes(), false
		for i = 1, hs:size() do if hs:at(i):getY() == row then on = true end end
		if on and not u:isInvincible() then hit[#hit + 1] = u end
	end
	if G.real(server) then G.anim(server, battle, hit, "aom/jap/fx/spSlash.json", true) end
	local list = {}
	for _, u in ipairs(hit) do list[#list + 1] = { u = u, hp = 20 * L(battle, side) } end
	local total = G.hurt(server, battle, list)
	for _, u in ipairs(hit) do if u:isAlive() then G.stun(server, battle, u, 1, nil, true) end end
	fire(server, battle, side, 83, {}, { #hit, total })
	if G.real(server) then server:refreshBattleUnits(battle) end
end
function A.amenouzume(server, battle, side)
	local list = mine(battle, side)
	if list[1] then G.spell(server, battle, list[1], "core:cure", list) end
	for _, u in ipairs(mine(battle, side)) do G.add(server, battle, u, { type = "MORALE", val = 2, turns = 2, tag = "aomJapUzumeUlt" }) end
	fire(server, battle, side, 84)
	if G.real(server) then G.anim(server, battle, mine(battle, side), G.FX.revive, true); server:refreshBattleUnits(battle) end
end
function A.inari(server, battle, side)
	local hit, dmg = {}, 5 * L(battle, side)
	for _, u in ipairs(foes(battle, side)) do
		if not enemyHalf(side, u:getPosition():getX()) and not u:hasBonuses({ type = "FLYING" }) then
			hit[#hit + 1] = u
			G.add(server, battle, u, { type = "STACKS_SPEED", val = -3, turns = 2, tag = "aomJapInariUlt" })
			G.tint(server, battle, u, "swamp")      -- 832
			if G.human(battle, u) and not G.immune(u, "water") then G.bleed(server, battle, u, dmg, 2) end
		end
	end
	fire(server, battle, side, 85, {}, { #hit })
	if G.real(server) then G.anim(server, battle, hit, "aom/jap/fx/spSwamp.json", true); server:refreshBattleUnits(battle) end
end
function A.takeminakata(server, battle, side)
	local n = 2 * #mine(battle, side)
	local u = summon(server, battle, side, "aom-takamagahara:aomJapHuntWolf", n)
	fire(server, battle, side, 86, {}, { n })
	if G.real(server) then
		if u then G.anim(server, battle, { u }, "aom/jap/fx/spHunt.json", true) end
		server:refreshBattleUnits(battle)
	end
end
function A.raijin(server, battle, side)
	local c = densest(battle, side)
	if c == nil then return end
	local hit = {}
	for _, u in ipairs(foes(battle, side)) do
		if G.dist(c, u) <= 3 and not u:isInvincible() and not G.immune(u, "air") then hit[#hit + 1] = u end
	end
	if G.real(server) then G.anim(server, battle, hit, "aom/jap/fx/spThunder.json", true) end
	local list = {}
	for _, u in ipairs(hit) do list[#list + 1] = { u = u, hp = 6 * L(battle, side) } end
	local total = G.hurt(server, battle, list)
	for _, u in ipairs(hit) do if u:isAlive() then G.stun(server, battle, u, 1, nil, true) end end
	fire(server, battle, side, 87, {}, { #hit, total })
	if G.real(server) then server:refreshBattleUnits(battle) end
end
function A.fujin(server, battle, side, row)
	local hit = {}
	for _, u in ipairs(foes(battle, side)) do
		local hs, on = u:getHexes(), false
		for i = 1, hs:size() do if hs:at(i):getY() == row then on = true end end
		if on and not u:isInvincible() and not u:hasBonuses({ type = "FLYING" }) then hit[#hit + 1] = u end
	end
	if G.real(server) then G.anim(server, battle, hit, "aom/jap/fx/spGust.json", true) end
	local list = {}
	for _, u in ipairs(hit) do list[#list + 1] = { u = u, hp = 6 * L(battle, side) } end
	local total = G.hurt(server, battle, list)
	local pushed = 0
	for _, u in ipairs(hit) do if pushRow(server, battle, side, u, 3) then pushed = pushed + 1 end end
	fire(server, battle, side, 88, {}, { #hit, total, pushed })
	if G.real(server) then server:refreshBattleUnits(battle) end
end
-- 837 Susanoo: Yashiori sake makes the living enemy stack with the most health drunk (siege machines and towers excluded); our myth units' +25% against it is attached per hit in onBeforeAttack
function A.susanoo(server, battle, side)
	local best = nil
	for _, u in ipairs(foes(battle, side)) do
		if u:isLiving() and not u:isInvincible() and (best == nil or u:getAvailableHealth() > best:getAvailableHealth()) then best = u end
	end
	if best == nil then return end
	local d = math.max(2, math.floor(L(battle, side) / 2))
	G.add(server, battle, best, { type = "NO_RETALIATION", val = 0, turns = 3, hidden = true, tag = "aomJapSusaUlt" })
	G.add(server, battle, best, { type = "PRIMARY_SKILL", subtype = "primarySkill.defence", val = -d, turns = 3, hidden = true, tag = "aomJapSusaUlt" })
	G.add(server, battle, best, { type = "AOM_JAP_YAMATA_DRUNK", val = side + 1, turns = 3, tag = "aomJapSusaMark" })
	G.tint(server, battle, best, "drunk")
	if G.real(server) then G.anim(server, battle, { best }, G.FX.terror, true) end
	fire(server, battle, side, 99, { G.name(best) }, { d })
	if G.real(server) then server:refreshBattleUnits(battle) end
end
function A.watatsumi(server, battle, side, ring)
	local c = densest(battle, side)
	if c == nil then return end
	local hit = {}
	for _, u in ipairs(foes(battle, side)) do
		if G.dist(c, u) <= ring and not u:isInvincible() and not G.immune(u, "water") then hit[#hit + 1] = u end
	end
	if G.real(server) then G.anim(server, battle, hit, "aom/jap/fx/spTyphoon.json", true) end
	local list = {}
	for _, u in ipairs(hit) do list[#list + 1] = { u = u, hp = 8 * L(battle, side) } end
	local total = G.hurt(server, battle, list)
	set(server, battle, side, "AOM_JAP_UL_USED", 1)
	if G.real(server) then G.log(server, battle, 89, {}, { ring, #hit, total }); server:refreshBattleUnits(battle) end
end

-- ---------- 826 full-screen animation: each god's ultimate shows a full-screen image the first time it fires (aomJapLib.screenOnce, once per side)
local SCRN = { amaterasu = "UltAmaterasu", tsukuyomi = "UltTsukuyomi", hachiman = "UltHachiman", takemikazuchi = "UltTakemikazuchi", amenouzume = "UltAmenouzume",
	inari = "UltInari", takeminakata = "UltTakeminakata", raijin = "UltRaijin", fujin = "UltFujin", watatsumi = "UltWatatsumi" }
for m, nm in pairs(SCRN) do
	local f = A[m]
	A[m] = function(server, battle, side, ...)
		G.screenOnce(server, battle, side, nm)
		return f(server, battle, side, ...)
	end
end

-- ---------- Sacred Gate: after our hero first casts a god power, the effect of that god power happens once more (called by aomJapGpCommon.advance; again is the "once more" given by that god power's effect script)
local RECAST = false
function Script.afterGodPower(server, battle, side, key, again)
	if RECAST or again == nil or not G.real(server) then return end
	local has = false
	for _, u in ipairs(mine(battle, side)) do
		u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) if b:getStacking() == "aomJapUltimate:okuninushi" then has = true end return false end)
	end
	if not has or used(battle, side) then return end
	G.screenOnce(server, battle, side, "UltOkuninushi")
	fire(server, battle, side, 90, {}, {})
	RECAST = true
	pcall(again)
	RECAST = false
	server:refreshBattleUnits(battle)
end

-- ---------- timing
function Script:onBattleStart(server, battle, unit)
	if not unit:isAlive() or not G.leader(battle, unit) then return end
	local side, m = unit:getSide(), self.mode
	set(server, battle, side, "AOM_JAP_UL_RD", 1)
	local hp = 0
	for _, u in ipairs(mine(battle, side)) do hp = hp + u:getAvailableHealth() end
	set(server, battle, side, "AOM_JAP_UL_HP0", hp)
	if m == "hachiman" or m == "takeminakata" or m == "susanoo" then A[m](server, battle, side)
	elseif not used(battle, side) then
		showUlt(server, battle, side, m)
		if G.real(server) and ULT[m] then G.log(server, battle, 760 + 2 * ULT[m][1] + (side == ENUM.BattleSide.attacker and 0 or 1), {}, {}); server:refreshBattleUnits(battle) end      -- 832 opening line: when the ultimate fires
	end
end
function Script:checkHalf(server, battle, side)
	if used(battle, side) then return end
	local hp0, hp = get(battle, side, "AOM_JAP_UL_HP0"), 0
	for _, u in ipairs(mine(battle, side)) do hp = hp + u:getAvailableHealth() end
	if hp0 > 0 and hp * 2 < hp0 then A.amaterasu(server, battle, side) end
end
function Script:checkCross(server, battle, side, who)
	if used(battle, side) then return end
	for _, u in ipairs(who and { who } or foes(battle, side)) do
		if u:isAlive() and u:getSide() ~= side and not enemyHalf(side, u:getPosition():getX()) and not (self.mode == "fujin" and u:hasBonuses({ type = "FLYING" })) then
			if self.mode == "inari" then A.inari(server, battle, side) else A.fujin(server, battle, side, u:getPosition():getY()) end
			return
		end
	end
end
function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or not G.leader(battle, unit) then return end
	local side, m = unit:getSide(), self.mode
	local rd = get(battle, side, "AOM_JAP_UL_RD") + 1
	set(server, battle, side, "AOM_JAP_UL_RD", rd)
	if m == "amaterasu" then self:checkHalf(server, battle, side)
	elseif (m == "takemikazuchi" or m == "raijin") and rd == 2 and not used(battle, side) then A[m](server, battle, side)
	elseif m == "tsukuyomi" and rd == 3 and not used(battle, side) then A.tsukuyomi(server, battle, side)
	elseif m == "watatsumi" and rd >= 3 and rd <= 5 then A.watatsumi(server, battle, side, rd - 2)
	elseif m == "inari" or m == "fujin" then self:checkCross(server, battle, side)
	end
end
-- S14: Inari (wolves) and Fujin's "crosses the middle line" only record during attack resolution and fire after that action ends (adding units mid-attack crashes the mobile version)
local CROSS = {}
function Script:onAfterAttacked(server, battle, unit, other, payload)
	local side, m = unit:getSide(), self.mode
	if m == "amaterasu" then self:checkHalf(server, battle, side)
	elseif (m == "inari" or m == "fujin") and other and not (payload and payload.ranged) then CROSS[unit:unitID()] = other:unitID() end
end
function Script:onActionFinished(server, battle, unit, other)
	local id = CROSS[unit:unitID()]
	if id == nil then return end
	CROSS[unit:unitID()] = nil
	local who = battle:getUnitByID(id)
	if who ~= nil and who:isAlive() then self:checkCross(server, battle, unit:getSide(), who) end
end
-- 837 Slaying the Orochi: when our myth units hit the drunk stack (marker value = side that served the sake + 1), this hit deals +25% damage
local SUSA = "aomJapSusaHit"
function Script:onBeforeAttack(server, battle, unit, other, payload)
	if self.mode ~= "susanoo" then return end
	G.dropTag(server, battle, unit, SUSA)
	if not unit:isAlive() or not G.myth(unit) then return end
	local t = payload and payload.targets and payload.targets[1] and payload.targets[1].unit or other
	if t == nil or not G.foe(battle, unit, t) or t:getBonusesValue({ type = "AOM_JAP_YAMATA_DRUNK" }) ~= unit:getSide() + 1 then return end
	G.add(server, battle, unit, { type = "GENERAL_DAMAGE_PREMY", val = 25, turns = 1, tag = SUSA, hidden = true })
end
function Script:onAfterAttack(server, battle, unit)
	if self.mode == "susanoo" then G.dropTag(server, battle, unit, SUSA) end
end
function Script:onSpellHit(server, battle, unit, other, payload)
	if self.mode ~= "amenouzume" or used(battle, unit:getSide()) or not unit:isAlive() or not payload or not payload.spell then return end
	if not payload.spell:isNegative() then return end
	A.amenouzume(server, battle, unit:getSide())
end
return Script
