-- Kannagara (Takamagahara racial skill one, S7): the whole army of every Takamagahara hero carries this script; by hero class (hidden AOM_JAP_GODN: 1 Amaterasu, 2 Tsukuyomi, 3 Susanoo) it runs one system,
-- skill level in the hidden AOM_JAP_SD_LV (0-3, 0 when not learned). A side's state is kept in hidden bonuses on each of its stacks (changed for the whole side at once). At Expert the other two systems also run, at half effect.
--   Amaterasu, Bushido: ranks are the stack experience of human units (S12 writes them into stack experience); in battle this only handles Expert's "human units regenerate +2 per turn" (+1 when shared).
--   Tsukuyomi, Moon Phases: our stacks gain 1 moon shadow when they wait, defend, or survive an attack; when full (not learned 8, Basic 8, Advanced 6, Expert 5; doubled when shared) the moon moves one phase:
--     the battle starts at new moon → waxing → full → waning → new moon (one cycle per battle, stops when back at new moon). Each phase lasts until the next change:
--       New moon: our stacks take -30% ranged and spell damage; when it comes back to new moon, a stack of Kitsune is summoned (hero level ÷ 3, at least 1, leave after the battle; when triggered by an attack, summoned after that action ends).
--       Waxing: Jorogumo Binding Silk and Shinigami Terrifying Roar chances and Return from Yomi counts +50% (AOM_JAP_MOON_WAX, read by the S5 scripts).
--       Full moon: after an active attack our stacks have a 30% chance to strike again (damage as a normal attack).
--       Waning: enemy Morale -1; terrified enemies stay terrified one more turn (AOM_JAP_MOON_WANE, read by aomJapFear).
--     Moon Call: 0/1/2/3 times per battle (+1 with Mysticism), used automatically when our hero casts a god power: the moon moves one phase at once. New Moon (Tsukuyomi's god power) moves a phase without using a charge.
--   Susanoo, Aramitama: our myth units gain 1 point when they attack, are attacked, or our hero casts a god power (each stack keeps its own AOM_JAP_ARA); when full (not learned 4, Basic 3, Expert 2; +2 when shared)
--     after that attack a finishing blow fires by itself: damage +50% more (+75% from Advanced), plus the unit's own move (Jorogumo binds, Kamaitachi slashes an adjacent stack, Umibozu pushes 2 hexes away, Shinigami terrifies, Asura throws one more fireball,
--     Yamata no Orochi bites every stack around it); if Thunder Strike / Gale Strike / Dragon Typhoon was cast this battle (not needed at Expert), the finishing blow also adds thunder (stun) / wind (push 1 hex) / tide (Speed -2 for two turns).
--     Yamata no Orochi link: when its Aramitama is full, the Orochi gets one more retaliation (this turn).
--   Kotodama (racial skill two): each god power our hero casts gives +1 moon shadow and +1 Aramitama (M.advance, called by the god power effect scripts); the god power is remembered, and the next different one gets +10/15/20% effect
--     (AOM_JAP_YAN, read by aomJapGpCommon.boost); after a Susanoo-class hero casts a Susanoo god power, the next god power gets +30% effect (AOM_JAP_GP_NEXT).
-- 826 (battle readability, Yu 12-12): the moon phase, moon shadow, Moon Call and Aramitama progress are shown as visible "status cells" on the units (AOM_JAP_SHOW_*, as Shenzhou's Way of the Three Sovereigns show());
--   the bonuses that do the work are all hidden; the waning-moon Morale on enemies is the named AOM_JAP_FX_WANE; battle log lines say which side and which effect, and each turn start writes one line of moon shadow progress (as Norse Favor);
--   Expert Bushido regeneration and the new-moon Kitsune also have log lines. Phase names in the log are no longer passed as raw text through replaceStrings (the engine looks them up as text IDs and fails); there is one line per phase instead.
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local KITSUNE = "aom-takamagahara:aomJapKitsune"
local PHASE = { [0] = "New Moon", [1] = "Waxing", [2] = "Full Moon", [3] = "Waning", [4] = "New Moon" }
local SUSANOO = { aomJapGpKusanagi = true, aomJapGpThunder = true, aomJapGpGust = true, aomJapGpTyphoon = true }
local GPIDX = { aomJapGpShield = 1, aomJapGpMoon = 2, aomJapGpKusanagi = 3, aomJapGpSwamp = 4, aomJapGpTree = 5, aomJapGpHunt = 6, aomJapGpShogun = 7,
	aomJapGpThunder = 8, aomJapGpGust = 9, aomJapGpSlash = 10, aomJapGpTyphoon = 11, aomJapGpGate = 12 }

-- ---------- A side's state (kept on every stack of that side, dead ones too)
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
	end
end
local function lv(battle, side) return math.min(3, get(battle, side, "AOM_JAP_SD_LV")) end
local function god(battle, side) return get(battle, side, "AOM_JAP_GODN") end
local function heroLv(battle, side) return math.max(1, get(battle, side, "AOM_JAP_HEROLV")) end
--- Whether this side runs a system: 1 for its own, 0.5 for the other two at Expert (or when the kingdom has the Floating Bridge of Heaven, S11 batch 3: AOM_JAP_GRAIL), otherwise 0
local function runs(battle, side, g)
	local mine = god(battle, side)
	if mine == 0 then return 0 end
	if mine == g then return 1 end
	if lv(battle, side) >= 3 or get(battle, side, "AOM_JAP_GRAIL") > 0 then return 0.5 end
	return 0
end
local function mine(battle, side) return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() == side and not u:hasBonuses({ type = "SIEGE_WEAPON" }) end) end
local function foes(battle, side) return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and u:getSide() ~= side and not u:hasBonuses({ type = "SIEGE_WEAPON" }) end) end
local function leader(battle, unit)
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == unit:getSide() and not u:isTurret() and u:hasBonuses({ type = "AOM_JAP_GODN" }) end)) do
		if u:unitID() < unit:unitID() then return false end
	end
	return true
end

-- ---------- Tsukuyomi, Moon Phases
local PH_TAGS = { "aomJapMoonNew", "aomJapMoonWax", "aomJapMoonFull", "aomJapMoonWane" }
local function clearPhase(server, battle, side)
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isTurret() end)) do
		for _, t in ipairs(PH_TAGS) do G.dropTag(server, battle, u, t) end
	end
end
local DEFER = false      -- In the middle of attack resolution (onAfterAttacked)
local grantPhase
local function summonFox(server, battle, side)
	local c = LIBRARY:getCreatureByName(KITSUNE)
	local pos = c and battle:getAvailableHex(c, side)
	if pos and pos:isValid() then
		local n = math.max(1, math.floor(heroLv(battle, side) / 3))
		server:addUnit(battle, { count = n, type = c, side = side, position = pos, summoned = true })
		local u = battle:getUnitByPos(pos, true)
		if u then
			local ph = get(battle, side, "AOM_JAP_MOON_PH")
			if ph > 0 then grantPhase(server, battle, side, ph - 1, { u }, false) end
			G.anim(server, battle, { u }, G.FX.appear, true)
		end
		G.log(server, battle, 78, {}, { n })
	end
end
local PH_ICON = { "moonNew", "moonWax", "moonFull", "moonWane" }
local QUIET = false      -- The phase change at battle start gets no log line of its own (the opening line covers it)
--- Bonuses a phase gives to a group of stacks (the ones that work are all hidden; our side gets the visible moon cell, enemies get the named waning Morale)
grantPhase = function(server, battle, side, ph, list, enemy)
	local function one(u, b) local c = {}; for k, v in pairs(b) do c[k] = v end; G.add(server, battle, u, c) end
	local tag = PH_TAGS[(ph % 4) + 1]
	for _, u in ipairs(list) do
		if enemy then
			if ph == 3 then
				one(u, { type = "MORALE", val = -1, tag = tag, hidden = true })
				one(u, { type = "AOM_JAP_FX_WANE", val = 1, tag = tag, icon = "aom/jap/abicons/moonWane.png" })
			end
		else
			if ph == 0 or ph == 4 then
				one(u, { type = "GENERAL_DAMAGE_REDUCTION", subtype = "damageTypeRanged", val = 30, tag = tag, hidden = true })
				one(u, { type = "SPELL_DAMAGE_REDUCTION", subtype = "spellSchool.any", val = 30, tag = tag, hidden = true })
			elseif ph == 1 then one(u, { type = "AOM_JAP_MOON_WAX", val = 50, tag = tag, hidden = true })
			elseif ph == 2 then one(u, { type = "AOM_JAP_MOON_FULL", val = 30, tag = tag, hidden = true })
			elseif ph == 3 then one(u, { type = "AOM_JAP_MOON_WANE", val = 1, tag = tag, hidden = true }) end
			one(u, { type = "AOM_JAP_MOON", val = (ph % 4) + 1, tag = tag, icon = "aom/jap/abicons/" .. PH_ICON[(ph % 4) + 1] .. ".png" })
		end
	end
end
--- Our moon cell: moon shadow progress (AOM_JAP_SHOW_SHADOW = shadow×100 + threshold, 9999 after a full cycle), Moon Calls left (AOM_JAP_SHOW_CHARGE)
local show
local function applyPhase(server, battle, side, ph, summon)
	clearPhase(server, battle, side)
	grantPhase(server, battle, side, ph, mine(battle, side), false)
	grantPhase(server, battle, side, ph, foes(battle, side), true)
	if summon and G.real(server) then
		if DEFER then set(server, battle, side, "AOM_JAP_MOON_FOX", 1)      -- Triggered by an attack: no units are added mid-attack; summon after the action ends
		else summonFox(server, battle, side) end
	end
	if G.real(server) then
		if not QUIET then
			G.anim(server, battle, mine(battle, side), "aom/jap/fx/spMoon.json", true)
			G.log(server, battle, 700 + side * 10 + (ph % 4), {}, {})
		end
		show(server, battle, side)
		server:refreshBattleUnits(battle)
		G.sync(server, battle)
	end
end
local function moonStep(server, battle, side)
	local ph = get(battle, side, "AOM_JAP_MOON_PH")      -- Stores phase + 1 (0 means not started yet)
	if ph == 0 or ph >= 5 then return end
	ph = ph + 1
	set(server, battle, side, "AOM_JAP_MOON_PH", ph)
	set(server, battle, side, "AOM_JAP_MOON_SH", 0)
	applyPhase(server, battle, side, ph - 1, ph - 1 == 4)
end
local function shadow(server, battle, side, n)
	local k = runs(battle, side, 2)
	if k == 0 or get(battle, side, "AOM_JAP_MOON_PH") >= 5 then return end
	local need = ({ 8, 8, 6, 5 })[lv(battle, side) + 1]
	if k < 1 then need = need * 2 end
	local s = get(battle, side, "AOM_JAP_MOON_SH") + n
	if s >= need then moonStep(server, battle, side) else set(server, battle, side, "AOM_JAP_MOON_SH", s); show(server, battle, side) end
end
local function shadowNeed(battle, side)
	local need = ({ 8, 8, 6, 5 })[lv(battle, side) + 1]
	if runs(battle, side, 2) < 1 then need = need * 2 end
	return need
end
show = function(server, battle, side)
	if not G.real(server) or runs(battle, side, 2) == 0 then return end
	local ph = get(battle, side, "AOM_JAP_MOON_PH")
	if ph == 0 then return end
	local sv = (ph >= 5) and 9999 or (get(battle, side, "AOM_JAP_MOON_SH") * 100 + shadowNeed(battle, side))
	local ch = get(battle, side, "AOM_JAP_MOON_CH")
	for _, u in ipairs(own(battle, side)) do
		G.dropTag(server, battle, u, "aomJapShowMoon")
		G.add(server, battle, u, { type = "AOM_JAP_SHOW_SHADOW", val = sv, tag = "aomJapShowMoon", icon = "aom/jap/abicons/moonShadow.png" })
		if ch > 0 and ph < 5 then G.add(server, battle, u, { type = "AOM_JAP_SHOW_CHARGE", val = ch, tag = "aomJapShowMoon", icon = "aom/jap/abicons/moonCharge.png" }) end
	end
end

-- ---------- Susanoo, Aramitama
local function araNeed(battle, side)
	local need = ({ 4, 3, 3, 2 })[lv(battle, side) + 1]
	if runs(battle, side, 3) < 1 then need = need + 2 end
	return need
end
--- Aramitama cell (on each myth stack): AOM_JAP_SHOW_ARA = (extras + 8×high damage)×100 + charge×10 + threshold; extras 1 thunder 2 wind 4 tide
local function riders(battle, side)
	local all = lv(battle, side) >= 3
	local r = 0
	if all or get(battle, side, "AOM_JAP_ARA_RAI") > 0 then r = r + 1 end
	if all or get(battle, side, "AOM_JAP_ARA_FU") > 0 then r = r + 2 end
	if all or get(battle, side, "AOM_JAP_ARA_SHIO") > 0 then r = r + 4 end
	return r
end
local function araShow(server, battle, u)
	if not G.real(server) or not u:isAlive() or not G.myth(u) or u:copy():isSummoned() then return end
	local side = u:getSide()
	if runs(battle, side, 3) == 0 then return end
	local need = araNeed(battle, side)
	local have = math.min(need, u:getBonusesValue({ type = "AOM_JAP_ARA" }))
	local v = (riders(battle, side) + (lv(battle, side) >= 2 and 8 or 0)) * 100 + have * 10 + need
	G.dropTag(server, battle, u, "aomJapShowAra")
	G.add(server, battle, u, { type = "AOM_JAP_SHOW_ARA", val = v, tag = "aomJapShowAra", icon = "aom/jap/abicons/" .. (have >= need and "araFull" or "ara") .. ".png" })
end
local function araShowAll(server, battle, side) for _, u in ipairs(mine(battle, side)) do araShow(server, battle, u) end end
local function charge(server, battle, u, n)
	if not u:isAlive() or not G.myth(u) or u:copy():isSummoned() then return end
	local side = u:getSide()
	if runs(battle, side, 3) == 0 then return end
	local need = araNeed(battle, side)
	local v = math.min(need, u:getBonusesValue({ type = "AOM_JAP_ARA" }) + n)
	G.drop(server, battle, u, "AOM_JAP_ARA")
	G.add(server, battle, u, { type = "AOM_JAP_ARA", val = v, hidden = true })
	araShow(server, battle, u)
	if v >= need and u:getCreature():getJsonKey():find("Orochi") and not u:hasBonuses({ type = "AOM_JAP_ARA_HEAD" }) then      -- Yamata no Orochi link
		G.add(server, battle, u, { type = "ADDITIONAL_RETALIATION", val = 1, turns = 1, tag = "aomJapAraHead" })
		G.add(server, battle, u, { type = "AOM_JAP_ARA_HEAD", val = 1, turns = 1, hidden = true })
	end
end
local function push(server, battle, side, v, k)
	if not v:isAlive() or v:getCreature():isDoubleWide() or v:isInvincible() then return end
	local dir = side == ENUM.BattleSide.attacker and 1 or -1
	local p, best = v:getPosition(), nil
	local arr = battle:getAllPossibleHexes()
	for s = 1, k do
		local h = nil
		for i = 1, arr:size() do local x = arr:at(i); if x:getX() == p:getX() + dir * s and x:getY() == p:getY() then h = x end end
		if h == nil or not h:isAvailable() or battle:getUnitByPos(h, true) ~= nil or not battle:isAccessibleForUnit(v, h) then break end
		best = h
	end
	if best then server:moveUnit(battle, v, best, true) end
end
local function finisher(server, battle, a, d)
	local side = a:getSide()
	G.drop(server, battle, a, "AOM_JAP_ARA")
	araShow(server, battle, a)
	local key = a:getCreature():getJsonKey()
	local rd = riders(battle, side)
	local pct = lv(battle, side) >= 2 and 75 or 50
	local list = { { u = d, hp = G.strike(a, d, pct) } }
	if key:find("Kamaitachi") then
		for _, v in ipairs(G.around(battle, d, function(v) return G.foe(battle, a, v) and v:unitID() ~= d:unitID() end)) do list[#list + 1] = { u = v, hp = G.strike(a, v, 100) }; break end
	elseif key:find("Orochi") then
		for _, v in ipairs(G.around(battle, a, function(v) return G.foe(battle, a, v) and v:unitID() ~= d:unitID() end)) do list[#list + 1] = { u = v, hp = G.strike(a, v, 50) } end
	elseif key:find("Asura") then
		local best = nil
		for _, v in ipairs(foes(battle, side)) do if v:unitID() ~= d:unitID() and (best == nil or G.dist(a, v) < G.dist(a, best)) then best = v end end
		if best and not G.immune(best, "fire") then list[#list + 1] = { u = best, hp = 15 * a:getCount() } end
	end
	G.anim(server, battle, { d }, G.FX.hit, true)
	local dmg = G.hurt(server, battle, list)
	if d:isAlive() then
		if key:find("Jorogumo") or key:find("Tsuchigumo") then G.add(server, battle, d, { type = "BIND_EFFECT", val = 0, turns = 2, tag = "aomJapAraBind" })
		elseif key:find("Umibozu") or key:find("UmiNyudo") or key:find("KuroBozu") then push(server, battle, side, d, 2)
		elseif key:find("Shinigami") then G.stun(server, battle, d, 1, "AOM_JAP_TERROR") end
		local all = lv(battle, side) >= 3
		if (all or get(battle, side, "AOM_JAP_ARA_RAI") > 0) and d:isAlive() then G.stun(server, battle, d, 1) end
		if (all or get(battle, side, "AOM_JAP_ARA_FU") > 0) and d:isAlive() then push(server, battle, side, d, 1) end
		if (all or get(battle, side, "AOM_JAP_ARA_SHIO") > 0) and d:isAlive() then G.add(server, battle, d, { type = "STACKS_SPEED", val = -2, turns = 3, tag = "aomJapAraTide" }) end
	end
	server:refreshBattleUnits(battle)
	G.log(server, battle, rd == 0 and 71 or (740 + rd), { G.name(a) }, { dmg })
end


--- 832 Kotodama cell (P2): on each of our stacks AOM_JAP_SHOW_YAN = last god power×100 + Kotodama tier×10 + Wisdom link×2 + god power chain; not shown without Kotodama and without a chain
local function yanShow(server, battle, side)
	if not G.real(server) then return end
	local yan, wis, last, nxt = get(battle, side, "AOM_JAP_YAN"), get(battle, side, "AOM_JAP_YAN_WIS"), get(battle, side, "AOM_JAP_GP_LAST"), get(battle, side, "AOM_JAP_GP_NEXT")
	local code = (yan >= 20 and 3) or (yan >= 15 and 2) or (yan > 0 and 1) or 0
	local v = last * 100 + code * 10 + ((wis > 0 and last == 0) and 2 or 0) + (nxt > 0 and 1 or 0)
	for _, u in ipairs(mine(battle, side)) do
		G.dropTag(server, battle, u, "aomJapShowYan")
		if code > 0 or nxt > 0 then G.add(server, battle, u, { type = "AOM_JAP_SHOW_YAN", val = v, tag = "aomJapShowYan", icon = "aom/jap/abicons/shikigami.png" }) end
	end
end
-- ---------- events
function Script:onBattleStart(server, battle, unit)
	if not leader(battle, unit) then return end
	local side = unit:getSide()
	yanShow(server, battle, side)      -- 832
	local yan = get(battle, side, "AOM_JAP_YAN")
	if yan > 0 and G.real(server) then G.log(server, battle, 750 + (side == ENUM.BattleSide.attacker and 0 or 1), {}, { yan }) end      -- 832 opening line: Kotodama
	if runs(battle, side, 2) > 0 then
		QUIET = true
		set(server, battle, side, "AOM_JAP_MOON_PH", 1)
		set(server, battle, side, "AOM_JAP_MOON_CH", lv(battle, side) + get(battle, side, "AOM_JAP_SD_MYST"))
		applyPhase(server, battle, side, 0, false)
		local shrine = get(battle, side, "AOM_JAP_SHRINE_MOON") > 0
		if shrine then      -- Tsukuyomi Palace (S8): the moon starts at waxing, one more Moon Call
			set(server, battle, side, "AOM_JAP_MOON_CH", get(battle, side, "AOM_JAP_MOON_CH") + 1)
			moonStep(server, battle, side)
		end
		QUIET = false
		if G.real(server) then      -- Opening line: which phase this side's moon starts at, how many moon shadows per phase, how many Moon Calls
			G.anim(server, battle, mine(battle, side), "aom/jap/fx/spMoon.json", true)
			G.log(server, battle, (shrine and 722 or 720) + side, {}, { shadowNeed(battle, side), get(battle, side, "AOM_JAP_MOON_CH") })
		end
	end
	if runs(battle, side, 3) > 0 and get(battle, side, "AOM_JAP_SHRINE_ARA") > 0 then      -- Izumo Grand Shrine (S8): myth units start with their Aramitama half charged
		local half = math.max(1, math.floor(araNeed(battle, side) / 2))
		for _, u in ipairs(mine(battle, side)) do
			if G.myth(u) and not u:copy():isSummoned() then G.drop(server, battle, u, "AOM_JAP_ARA"); G.add(server, battle, u, { type = "AOM_JAP_ARA", val = half, hidden = true }) end
		end
	end
	if runs(battle, side, 3) > 0 then araShowAll(server, battle, side) end
end
function Script:onRoundStart(server, battle, unit)
	if not unit:isAlive() or not leader(battle, unit) then return end
	local side = unit:getSide()
	local k = runs(battle, side, 1)
	if k > 0 and lv(battle, side) >= 3 then      -- Expert Bushido: human units regenerate every turn
		local hp = (k >= 1) and 2 or 1
		local n = 0
		for _, u in ipairs(mine(battle, side)) do
			if G.human(battle, u) and u:getAvailableHealth() < u:getTotalHealth() then
				if (server:healUnit(battle, u, hp, ENUM.HealLevel.heal, ENUM.HealPower.permanent) or 0) > 0 then n = n + 1 end      -- 2026-12-13 (QA14): count only if health was really restored
			end
		end
		if n > 0 and G.real(server) then G.log(server, battle, 77, {}, { n, hp }) end
	end
	-- Moon phases: stacks joining mid-battle (summons, Wretches, Hatamoto) get the current phase; write one line of moon shadow progress
	local ph = get(battle, side, "AOM_JAP_MOON_PH")
	if runs(battle, side, 2) > 0 and ph > 0 then
		local fresh = {}
		for _, u in ipairs(mine(battle, side)) do if not u:hasBonuses({ type = "AOM_JAP_MOON" }) then fresh[#fresh + 1] = u end end
		local fe = {}
		if (ph - 1) % 4 == 3 then for _, u in ipairs(foes(battle, side)) do if not u:hasBonuses({ type = "AOM_JAP_FX_WANE" }) then fe[#fe + 1] = u end end end
		if #fresh > 0 then grantPhase(server, battle, side, ph - 1, fresh, false) end
		if #fe > 0 then grantPhase(server, battle, side, ph - 1, fe, true) end
		if G.real(server) then
			show(server, battle, side)
			if ph < 5 then G.log(server, battle, 730 + side, {}, { get(battle, side, "AOM_JAP_MOON_SH"), shadowNeed(battle, side), get(battle, side, "AOM_JAP_MOON_CH") }) end
		end
	end
	if runs(battle, side, 3) > 0 then araShowAll(server, battle, side) end
end
function Script:onWait(server, battle, unit) if unit:isAlive() then shadow(server, battle, unit:getSide(), 1) end end
function Script:onDefend(server, battle, unit) if unit:isAlive() then shadow(server, battle, unit:getSide(), 1) end end
function Script:onAfterAttacked(server, battle, unit, attacker, payload)
	if not unit:isAlive() then return end
	DEFER = true
	shadow(server, battle, unit:getSide(), 1)
	DEFER = false
	charge(server, battle, unit, 1)
end
function Script:onActionFinished(server, battle, unit, other)
	for _, side in ipairs({ 0, 1 }) do
		if get(battle, side, "AOM_JAP_MOON_FOX") > 0 then
			set(server, battle, side, "AOM_JAP_MOON_FOX", 0)
			if G.real(server) then summonFox(server, battle, side); server:refreshBattleUnits(battle) end
		end
	end
end
function Script:onAfterAttack(server, battle, unit, target, payload)
	if not unit:isAlive() or not G.first(payload) then return end
	local side = unit:getSide()
	-- Full moon: 30% to strike again
	local full = unit:getBonusesValue({ type = "AOM_JAP_MOON_FULL" })
	if full > 0 and target and target:isAlive() and server:rollAbility(battle, unit, G.chance(unit, full)) then
		local d = G.hurt(server, battle, { { u = target, hp = G.strike(unit, target, 100, payload and payload.ranged) } })
		server:refreshBattleUnits(battle)
		G.log(server, battle, 72, { G.name(unit) }, { d })
	end
	if G.myth(unit) and runs(battle, side, 3) > 0 then
		charge(server, battle, unit, 1)
		if unit:getBonusesValue({ type = "AOM_JAP_ARA" }) >= araNeed(battle, side) and target and target:isAlive() then finisher(server, battle, unit, target) end
	end
end

--- Kotodama: our hero cast a god power (called by the god power effect scripts, real battle only)
function Script.advance(server, battle, side, spell)
	local key = (spell or ""):gsub("^.*:", "")
	-- The god power chain has been used this time
	set(server, battle, side, "AOM_JAP_GP_NEXT", 0)
	if GPIDX[key] then set(server, battle, side, "AOM_JAP_GP_LAST", GPIDX[key]) end
	if god(battle, side) == 3 and SUSANOO[key] then set(server, battle, side, "AOM_JAP_GP_NEXT", 30) end
	if key == "aomJapGpThunder" then set(server, battle, side, "AOM_JAP_ARA_RAI", 1) end
	if key == "aomJapGpGust" then set(server, battle, side, "AOM_JAP_ARA_FU", 1) end
	if key == "aomJapGpTyphoon" then set(server, battle, side, "AOM_JAP_ARA_SHIO", 1) end
	-- Moon phases: New Moon moves one phase; other god powers use one Moon Call
	if runs(battle, side, 2) > 0 then
		if key == "aomJapGpMoon" then moonStep(server, battle, side)
		else
			local ch = get(battle, side, "AOM_JAP_MOON_CH")
			if ch > 0 then set(server, battle, side, "AOM_JAP_MOON_CH", ch - 1); moonStep(server, battle, side) end
		end
	end
	if get(battle, side, "AOM_JAP_YAN") > 0 then      -- Kotodama learned: moon shadow and Aramitama +1 each
		shadow(server, battle, side, 1)
		for _, u in ipairs(mine(battle, side)) do charge(server, battle, u, 1) end
	end
	show(server, battle, side)
	yanShow(server, battle, side)      -- 832
	if runs(battle, side, 3) > 0 then araShowAll(server, battle, side) end
end
return Script
