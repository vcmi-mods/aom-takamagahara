-- Abilities of Takamagahara outside units and bosses (S11): mode picks the ability, val is the value.
--   leap      Leaping Slash (Tengu, Sojobo): after an active melee hit, the other enemies around the target take val% of this hit.
--   rage      Oni's Fury (Oni, Shuten-doji): Attack +val% while below half health at turn start; removed once back above half.
--   drown     Drag Under (Kappa): after an active hit, val% chance that the target loses its next turn.
--   wheel     Fire Wheel (Wanyudo): after an active attack, the enemies next to it burn for two turns (val × stack size per turn).
--   chain     Lightning Strike (Raiju): after every 3rd active attack, lightning jumps from the target to another enemy within 3 hexes, then once more (val% of this hit, halved each jump; air-immune units are unaffected).
--   ghostfire Ghost Fire, Fox Fire (Onmoraki, Nine-Tailed Fox, Kuzunoha): after an active hit, the target burns for two turns (val × stack size per turn).
--   chill     Chilling Breath (Yuki-onna): after a ranged hit, the target gets Speed -val for two turns.
--   curse     Talisman (Onmyoji, Abe no Seimei): after a ranged hit, val% chance to give the target a random negative spell (Slow, Weakness, Curse, Misfortune).
--   kage      Shadow Strike (the Shinobi commander, S11 batch 3): at the start of each turn, our 1 stack with the most total health (1 more per 10 hero levels) takes -val% ranged damage this turn.
--   drum      Belly Drum (the Tanuki summoned by the commander): after being attacked in melee, val% chance to drum, adjacent enemies Morale -1 for two turns.
--   wretch    Summon Wretches (Onmoraki): at the start, summons stack size × val Wretches.
--   masakado  Vengeful New Emperor (specialty of the hero Taira no Masakado, round 798): at the start, summons hero level × val Wretches, once per side.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function ok(battle, unit, u)
	return G.foe(battle, unit, u) and not u:isInvincible() and not u:isTurret() and not u:hasBonuses({ type = "SIEGE_WEAPON" })
end
local CURSES = { "core:slow", "core:weakness", "core:curse", "core:misfortune" }

local function kage(self, server, battle, unit)
	if not unit:isAlive() or unit:isGhost() then return end
	local n = 1 + math.floor(math.max(0, unit:getBonusesValue({ type = "AOM_JAP_HEROLV" })) / 10)
	local list = battle:getUnitsIf(function(v) return v:isAlive() and not v:isGhost() and not v:isTurret() and v:getSide() == unit:getSide() and not v:hasBonuses({ type = "SIEGE_WEAPON" }) end)
	table.sort(list, function(a, b) if a:getAvailableHealth() ~= b:getAvailableHealth() then return a:getAvailableHealth() > b:getAvailableHealth() end return a:unitID() < b:unitID() end)
	for _, v in ipairs(list) do G.dropTag(server, battle, v, "aomJapKage"); G.dropTag(server, battle, v, "aomJapKageMark") end
	local got = {}
	for i = 1, math.min(n, #list) do
		local v = list[i]
		G.add(server, battle, v, { type = "GENERAL_DAMAGE_REDUCTION", subtype = "damageTypeRanged", val = self.val or 30, turns = 1, tag = "aomJapKage" })
		G.add(server, battle, v, { type = "AOM_JAP_KAGE", val = self.val or 30, turns = 1, tag = "aomJapKageMark" })
		got[#got + 1] = v
	end
	if #got == 0 or not G.real(server) then return end      -- 2026-12-13 (QA14): no refresh and no battle log during AI simulation
	server:refreshBattleUnits(battle)
	G.log(server, battle, 94, {}, { #got })
end

local function masakado(self, server, battle, unit)
	if unit:isGhost() or unit:isTurret() then return end
	for _, v in ipairs(battle:getUnitsIf(function(v) return v:getSide() == unit:getSide() and not v:isTurret() and v:hasBonuses({ type = "AOM_JAP_MASAKADO" }) end)) do
		if v:unitID() < unit:unitID() then return end      -- Every stack has the hero's bonus; only the stack with the lowest ID summons
	end
	local c = LIBRARY:getCreatureByName("aom-takamagahara:aomJapWretch")
	if c == nil then return end
	local pos = battle:getAvailableHex(c, unit:getSide())
	if not pos or not pos:isValid() then return end
	local n = math.max(1, math.floor(math.max(1, unit:getBonusesValue({ type = "AOM_JAP_HEROLV" })) * (self.val or 2)))
	G.screenOnce(server, battle, unit:getSide(), "Masakado")
	server:addUnit(battle, { count = n, type = c, side = unit:getSide(), position = pos, summoned = true })
	local u = battle:getUnitByPos(pos, true)
	if u then G.anim(server, battle, { u }, G.FX.appear, true) end
	server:refreshBattleUnits(battle)
	G.log(server, battle, 97, {}, { n })
end

function Script:onBattleStart(server, battle, unit)
	if self.mode == "kage" then return kage(self, server, battle, unit) end      -- No onRoundStart on the first round
	if self.mode == "masakado" then return masakado(self, server, battle, unit) end
	if self.mode ~= "wretch" or not unit:isAlive() or unit:isGhost() or unit:isClone() then return end
	local c = LIBRARY:getCreatureByName("aom-takamagahara:aomJapWretch")
	if c == nil then return end
	local pos = battle:getAvailableHex(c, unit:getSide())
	if not pos or not pos:isValid() then return end
	local n = math.max(1, unit:getCount() * (self.val or 2))
	server:addUnit(battle, { count = n, type = c, side = unit:getSide(), position = pos, summoned = true })
	local u = battle:getUnitByPos(pos, true)
	if u then G.anim(server, battle, { u }, G.FX.appear, true) end
	server:refreshBattleUnits(battle)
	G.log(server, battle, 95, { G.name(unit) }, { n })
end

function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	if self.mode ~= "drum" or not unit:isAlive() or unit:isGhost() or payload == nil or payload.ranged then return end
	if attacker == nil or not G.foe(battle, unit, attacker) then return end
	if not server:rollAbility(battle, unit, G.chance(unit, self.val or 25)) then return end
	local hits = G.around(battle, unit, function(v) return ok(battle, unit, v) end)
	if #hits == 0 then return end
	for _, v in ipairs(hits) do
		G.dropTag(server, battle, v, "aomJapDrum")
		G.add(server, battle, v, { type = "MORALE", val = -1, turns = 3, tag = "aomJapDrum" })
	end
	server:refreshBattleUnits(battle)
	G.log(server, battle, 96, {}, { #hits })
end

function Script:onRoundStart(server, battle, unit)
	if self.mode == "kage" then return kage(self, server, battle, unit) end
	if self.mode ~= "rage" or not unit:isAlive() or unit:isGhost() then return end
	local low = unit:getAvailableHealth() * 2 < unit:getTotalHealth()
	local on = unit:hasBonuses({ type = "AOM_JAP_RAGE" })
	if low and not on then
		local add = math.max(1, math.floor(unit:getAttack(false) * (self.val or 50) / 100))
		G.add(server, battle, unit, { type = "PRIMARY_SKILL", subtype = "primarySkill.attack", val = add, tag = "aomJapRage" })
		G.add(server, battle, unit, { type = "AOM_JAP_RAGE", val = self.val or 50, tag = "aomJapRageMark" })
		G.anim(server, battle, { unit }, G.FX.fire, true)
		if G.real(server) then      -- 2026-12-13 (QA14): no refresh and no battle log during AI simulation
			server:refreshBattleUnits(battle)
			G.log(server, battle, 31, { G.name(unit) }, {})
		end
	elseif on and not low then
		G.dropTag(server, battle, unit, "aomJapRage")
		G.dropTag(server, battle, unit, "aomJapRageMark")
		if G.real(server) then server:refreshBattleUnits(battle) end      -- 2026-12-13 (QA14)
	end
end

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not G.first(payload) or not unit:isAlive() then return end
	local m = self.mode
	local main = payload.targets[1]
	local u = main and main.unit
	local hit = u ~= nil and (main.damage or 0) > 0
	if m == "leap" then
		if payload.ranged or not hit then return end
		local seen = { [unit:unitID()] = true }
		for _, t in ipairs(payload.targets) do if t.unit then seen[t.unit:unitID()] = true end end
		local hp = math.max(1, math.floor(main.damage * (self.val or 30) / 100))
		local hits = G.around(battle, u, function(v) return ok(battle, unit, v) and not seen[v:unitID()] end)
		if #hits == 0 then return end
		local list = {}
		for _, v in ipairs(hits) do list[#list + 1] = { u = v, hp = hp } end
		G.anim(server, battle, hits, G.FX.whirl, true)
		local total = G.hurt(server, battle, list)
		server:refreshBattleUnits(battle)
		if total > 0 then G.log(server, battle, 30, { G.name(unit) }, { #hits, total }) end
	elseif m == "drown" then
		if not hit or not ok(battle, unit, u) then return end
		if not server:rollAbility(battle, unit, G.chance(unit, self.val or 20)) then return end
		G.stun(server, battle, u, 1, "AOM_JAP_TERROR")
		G.anim(server, battle, { u }, G.FX.wave, true)
		server:refreshBattleUnits(battle)
		G.log(server, battle, 32, { G.name(u) }, {})
	elseif m == "wheel" then
		local hits = G.around(battle, unit, function(v) return ok(battle, unit, v) end)
		local n, dmg = 0, (self.val or 3) * unit:getCount()
		for _, v in ipairs(hits) do if G.ignite(server, battle, v, dmg, 2) then n = n + 1 end end
		if n == 0 then return end
		G.anim(server, battle, hits, G.FX.fire, true)
		server:refreshBattleUnits(battle)
		G.log(server, battle, 33, { G.name(unit) }, { n })
	elseif m == "ghostfire" then
		if not hit or not ok(battle, unit, u) then return end
		if not G.ignite(server, battle, u, (self.val or 2) * unit:getCount(), 2) then return end
		G.anim(server, battle, { u }, G.FX.fire, true)
		server:refreshBattleUnits(battle)
		G.log(server, battle, 35, { G.name(u) }, {})
	elseif m == "chill" then
		if not payload.ranged or not hit or not ok(battle, unit, u) or G.immune(u, "water") then return end
		G.dropTag(server, battle, u, "aomJapChill")
		G.dropTag(server, battle, u, "aomJapChillMark")
		G.add(server, battle, u, { type = "STACKS_SPEED", val = -(self.val or 2), turns = 3, tag = "aomJapChill" })
		G.add(server, battle, u, { type = "AOM_JAP_CHILLED", val = self.val or 2, turns = 3, tag = "aomJapChillMark" })
		G.anim(server, battle, { u }, G.FX.storm, true)
		server:refreshBattleUnits(battle)
		G.log(server, battle, 36, { G.name(u) }, {})
	elseif m == "curse" then
		if not payload.ranged or not hit or not ok(battle, unit, u) then return end
		if not server:rollAbility(battle, unit, G.chance(unit, self.val or 25)) then return end
		G.spell(server, battle, unit, CURSES[server:rngInt(1, #CURSES)], { u })
		if G.real(server) then server:refreshBattleUnits(battle); G.log(server, battle, 37, { G.name(u) }, {}) end
	elseif m == "chain" then
		if not hit then return end
		local n = unit:getBonusesValue({ type = "AOM_JAP_RAI_N" }) + 1
		G.drop(server, battle, unit, "AOM_JAP_RAI_N")
		if n < 3 then G.add(server, battle, unit, { type = "AOM_JAP_RAI_N", val = n, hidden = true }); return end
		local done, from, hp, list, us = { [u:unitID()] = true }, u, main.damage * (self.val or 60) / 100, {}, {}
		for _ = 1, 2 do
			local best, bd = nil, 99
			for _, v in ipairs(G.within(battle, from, 3, function(v) return ok(battle, unit, v) and not done[v:unitID()] and not G.immune(v, "air") end)) do
				local d = G.dist(from, v)
				if d < bd then best, bd = v, d end
			end
			if best == nil or hp < 1 then break end
			done[best:unitID()] = true; list[#list + 1] = { u = best, hp = math.floor(hp) }; us[#us + 1] = best
			from, hp = best, hp / 2
		end
		if #list == 0 then return end
		G.anim(server, battle, us, G.FX.storm, true)
		local total = G.hurt(server, battle, list)
		server:refreshBattleUnits(battle)
		if total > 0 then G.log(server, battle, 34, { G.name(unit) }, { #list, total }) end
	end
end
return Script
