--- Shared by Takamagahara S5 (only referenced by require("aom-takamagahara:combat/aomJapLib"), not registered as a script; rewritten from Shenzhou aomChiLib).
local M = {}
local P = require("aom-takamagahara:lib/kadAiProxy")      -- Precise bonus removal (checklist: does not also remove other markers of the same eight fields)
-- Unit ability effects (833, Yu 12-12: the procedural ones of 832 looked too far from the original): now baked from the original Age of Mythology; the st* effects baked for Shenzhou are copied into this mod (hit, burning, fireball, bleeding,
-- appear, revive, fear, wave, aim; 834 raised by unit height: hit 20, fear 45, wave 40, whirlwind 30 pixels (the whirlwind is stWhirl, a raised copy of spGust; the god power itself is unchanged); install_r833.ps1 copies them and fixes basepath, no cross-mod references); web, whirlwind and thunderstorm use this mod's own baked god power effects
M.FX = { hit = "aom/jap/fx/stHit.json", fire = "aom/jap/fx/stFire.json", bleed = "aom/jap/fx/stBleed.json", web = "aom/jap/fx/spSwamp.json",
	whirl = "aom/jap/fx/stWhirl.json", appear = "aom/jap/fx/stAppear.json", revive = "aom/jap/fx/stRevive.json", terror = "aom/jap/fx/stTerror.json",
	fireball = "aom/jap/fx/stFireball.json", storm = "aom/jap/fx/spThunder.json", wave = "aom/jap/fx/stWave.json", aim = "aom/jap/fx/stAim.json" }
function M.real(server) return not server.describeChanges or server:describeChanges() end
function M.add(server, battle, u, b)
	b.valueType = b.valueType or ENUM.BonusValueType.baseNumber
	if b.tag then b.sourceID = b.tag; b.stacking = b.tag; b.tag = nil end
	b.sourceType = b.sourceType or ENUM.BonusSource.other
	if b.turns and not b.duration then b.duration = ENUM.BonusDuration.nTurns end
	b.duration = b.duration or ENUM.BonusDuration.oneBattle
	server:addUnitBonus(battle, u, b, false)
end
function M.drop(server, battle, u, t)
	local old = u:getBonuses({ type = t })
	if old:size() > 0 then P.removeExact(server, battle, u, old) end
end
--- remove bonuses added by M.add with a tag (matched by stacking; BonusFilter has no sourceID field, { sourceID = x } is ignored and returns all bonuses)
function M.dropTag(server, battle, u, tag, t)
	local old = u:getBonuses(t and { type = t } or {}):filter(function(b) return b:getStacking() == tag end)
	if old:size() > 0 then P.removeExact(server, battle, u, old) end
end
function M.foe(battle, a, v) return v ~= nil and v:isAlive() and not v:isGhost() and battle:isHostile(a, v) end
function M.ally(battle, a, v) return v ~= nil and v:isAlive() and not v:isGhost() and not battle:isHostile(a, v) and v:unitID() ~= a:unitID() end
--- Myth units: units carrying the AOM_JAP_MYTH marker (the myth units of every Age of Mythology pantheon have it)
function M.myth(u) return u:hasBonuses({ type = "AOM_JAP_MYTH" }) end
--- Human units: kad-mechanics' KAD_HUMANOID; without kad installed (nobody on the field has this marker), every non-myth unit counts
local KAD = nil      -- Does the bonus type KAD_HUMANOID exist (without kad-mechanics the engine does not know this name and a direct query raises an error)
function M.human(battle, u)
	if KAD == nil then KAD = pcall(function() return u:hasBonuses({ type = "KAD_HUMANOID" }) end) end
	if not KAD then return not M.myth(u) end
	if u:hasBonuses({ type = "KAD_HUMANOID" }) then return not M.myth(u) end      -- S12: humanoid myth units such as Oni and Asura do not count as human units
	local any = battle:getUnitsIf(function(x) return x:hasBonuses({ type = "KAD_HUMANOID" }) end)
	return #any == 0 and not M.myth(u)
end
--- School immunity (spell school immunity, negative effect immunity, per school or all)
function M.immune(u, school)
	return u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool." .. school }) or u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool.any" })
		or u:hasBonuses({ type = "NEGATIVE_EFFECTS_IMMUNITY", subtype = "spellSchool." .. school }) or u:hasBonuses({ type = "NEGATIVE_EFFECTS_IMMUNITY", subtype = "spellSchool.any" })
end
--- Adjacent stacks (deduplicated)
function M.around(battle, u, pred)
	local hexes, out, seen = u:getSurroundingHexes(), {}, { [u:unitID()] = true }
	for i = 1, hexes:size() do
		local v = battle:getUnitByPos(hexes:at(i), true)
		if v and not seen[v:unitID()] and pred(v) then seen[v:unitID()] = true; out[#out + 1] = v end
	end
	return out
end
--- Hex distance (as engine BattleHex::getDistance); a stack uses the nearest of the hexes it occupies
function M.hexDist(a, b)
	local y1, y2 = a:getY(), b:getY()
	local x1, x2 = a:getX() + math.floor(y1 / 2), b:getX() + math.floor(y2 / 2)
	local dx, dy = x2 - x1, y2 - y1
	if (dx >= 0 and dy >= 0) or (dx < 0 and dy < 0) then return math.max(math.abs(dx), math.abs(dy)) end
	return math.abs(dx) + math.abs(dy)
end
function M.dist(u, v)
	local a, b, best = u:getHexes(), v:getHexes(), 99
	for i = 1, a:size() do for j = 1, b:size() do best = math.min(best, M.hexDist(a:at(i), b:at(j))) end end
	return best
end
--- within n hexes (excluding itself)
function M.within(battle, u, n, pred)
	return battle:getUnitsIf(function(v) return v:unitID() ~= u:unitID() and v:isAlive() and not v:isGhost() and not v:isTurret() and M.dist(u, v) <= n and pred(v) end)
end
function M.anim(server, battle, units, fx, deferred)
	if #units == 0 or fx == nil or not M.real(server) then return end
	local l = {}
	for _, v in ipairs(units) do l[#l + 1] = { unit = v } end
	server:showBattleAnimation(battle, l, fx, "", 1.0, deferred ~= false)
end
function M.hurt(server, battle, list)   -- list = { {u, hp} }, returns total damage
	local total = 0
	for _, h in ipairs(list) do
		local d = math.min(h.hp, h.u:getAvailableHealth())
		if d > 0 then total = total + (server:damageUnit(battle, h.u, d) or 0) end      -- 2026-12-13 (QA14): add up the damage actually dealt by damageUnit
	end
	return total
end
function M.log(server, battle, line, strs, nums)
	server:appendLog(battle, { append = { "core.bonus.AOM_JAP_LOG.description." .. line }, replaceStrings = strs or {}, replaceNumbers = nums or {} })
end
--- The "representative" of a side: the living stack with the lowest id (scripts carried by the whole army let only it write the log once)
function M.leader(battle, unit)
	local best = nil
	for _, x in ipairs(battle:getUnitsIf(function(x) return x:isAlive() and not x:isGhost() and not x:isTurret() and x:getSide() == unit:getSide() end)) do
		if best == nil or x:unitID() < best then best = x:unitID() end
	end
	return best == unit:unitID()
end
function M.name(u) return u:getCreature():getNameTextID(u:getCount()) end
--- average damage of one creature x count (by attack-defense difference, 5% per point, capped at +-60%): for script damage
function M.strike(a, d, pct, ranged)
	ranged = ranged == true
	local avg = (a:getMinDamage(ranged) + a:getMaxDamage(ranged)) / 2 * a:getCount()
	local k = (a:getAttack(ranged) - d:getDefense(ranged)) * 0.05
	k = math.max(-0.6, math.min(0.6, k))
	return math.max(1, math.floor(avg * (1 + k) * (pct or 100) / 100))
end
--- a state for one round (rest of this round + the whole next round): nTurns drops at the end of this round, so use turns+1
--- fresh = true: triggered at round start, before the stack has acted this round: lasts exactly `turns` rounds, without the extra one (it would lose two full rounds)
function M.stun(server, battle, u, turns, mark, fresh)
	M.add(server, battle, u, { type = "NOT_ACTIVE", val = 0, turns = (turns or 1) + (fresh and 0 or 1), hidden = true })
	M.add(server, battle, u, { type = "NO_RETALIATION", val = 0, turns = (turns or 1) + (fresh and 0 or 1), hidden = true })      -- stunned stacks cannot retaliate
	M.add(server, battle, u, { type = mark or "AOM_JAP_STUNNED", val = turns or 1, turns = (turns or 1) + (fresh and 0 or 1) })      -- a stun without its own marker also shows the visible Stunned icon
	M.tint(server, battle, u, mark == "AOM_JAP_TERROR" and "terror" or "stun")
end
--- 832 tint when hit (as the kad H6 frost): cast a hidden spell aomJapTint* (its animation has a colorMuxer, config/battleEffects.json); the tint stays as long as the spell's marker does;
--- when the effect ends, combat/aomJapTint removes the marker at turn start and the colour fades. Passive casts write no battle log.
M.TINT = { stun = { "aom-takamagahara:aomJapTintStun", "AOM_JAP_TINT_STUN" }, terror = { "aom-takamagahara:aomJapTintTerror", "AOM_JAP_TINT_TERROR" },
	aged = { "aom-takamagahara:aomJapTintAged", "AOM_JAP_TINT_AGED" }, drunk = { "aom-takamagahara:aomJapTintDrunk", "AOM_JAP_TINT_DRUNK" },
	swamp = { "aom-takamagahara:aomJapTintSwamp", "AOM_JAP_TINT_SWAMP" } }
function M.tint(server, battle, u, kind)
	local e = M.TINT[kind]
	if e == nil or u == nil or not M.real(server) or not u:isAlive() or u:hasBonuses({ type = e[2] }) then return end
	local sp = LIBRARY:getSpellByName(e[1])
	if sp == nil then return end
	local ok = pcall(function() server:castSpell(battle, u, sp, { u }, 0) end)
	if not ok then return end
	local v = battle:getUnitByID(u:unitID())
	if v and v:hasBonuses({ type = e[2] }) and v:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == "aomJapTint" end):size() == 0 then
		M.add(server, battle, v, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapTint", val = 1, hidden = true, tag = "aomJapTint" })
	end
end
--- Burning (aomJapBurn): dmg fire damage at the start of each turn, for turns turns; fire-immune units are not affected (bleeding uses the same script, see M.bleed)
function M.ignite(server, battle, u, dmg, turns)
	if not u:isAlive() or M.immune(u, "fire") or dmg <= 0 then return false end
	M.drop(server, battle, u, "AOM_JAP_BURNING")
	M.dropTag(server, battle, u, "aomJapBurn")
	M.add(server, battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapBurn", val = dmg, turns = turns + 1, tag = "aomJapBurn", hidden = true })
	M.add(server, battle, u, { type = "AOM_JAP_BURNING", val = dmg, turns = turns + 1 })
	return true
end
--- Bleeding (Kamaitachi Trio, Tsuchigumo's Binding Silk): dmg damage at the start of each turn, for turns turns; no school immunity, non-living units do not bleed
function M.bleed(server, battle, u, dmg, turns)
	if not u:isAlive() or not u:isLiving() or dmg <= 0 then return false end
	M.dropTag(server, battle, u, "aomJapBleed")
	M.drop(server, battle, u, "AOM_JAP_BLEEDING")
	M.add(server, battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapBurn", val = dmg, addInfo = { mode = "bleed" }, turns = turns + 1, tag = "aomJapBleed", hidden = true })
	M.add(server, battle, u, { type = "AOM_JAP_BLEEDING", val = dmg, turns = turns + 1 })
	return true
end
function M.unburn(server, battle, u)
	M.dropTag(server, battle, u, "aomJapBurn")
	M.drop(server, battle, u, "AOM_JAP_BURNING")
end
function M.spell(server, battle, caster, name, list)
	if not M.real(server) or #list == 0 then return end
	local sp = LIBRARY:getSpellByName(name)
	if sp ~= nil then server:castSpell(battle, caster, sp, list, 0) end
end
--- this is an active attack (not a retaliation, not a second strike)
function M.first(payload) return payload and payload.targets and not payload.isCounter and (payload.attackIndex or 0) == 0 end
--- Chance of chance-based abilities: Changechance (hidden CHANGECHANCE_BOOST of changechanceskill) and Tsukuyomi's waxing moon (AOM_JAP_MOON_WAX) scale it up proportionally, at most 100
function M.chance(unit, base)
	local ok, v = pcall(function() return unit:getBonusesValue({ type = "CHANGECHANCE_BOOST" }) end)
	if not ok or type(v) ~= "number" or v < 0 then v = 0 end
	v = v + unit:getBonusesValue({ type = "AOM_JAP_MOON_WAX" })
	return math.min(100, math.floor((base or 0) * (100 + v) / 100))
end
--- Summon entrance (S7): first play this unit's own entrance animation on the empty hex (aom/jap/fx/birth*, only units rendered in group 30 of S3 have one), then summon; returns false for units without one
local BIRTH = {}
function M.birth(server, battle, c, side, hex)
	if c == nil or hex == nil or not M.real(server) then return false end
	local key = c:getJsonKey(); key = key:gsub("^.*:", "")
	local nm = BIRTH[key]
	if nm == nil then return false end
	server:showBattleAnimation(battle, { { hex = hex } }, "aom/jap/fx/birth" .. nm .. ((side == ENUM.BattleSide.attacker) and "R" or "L") .. ".json", "", 1.0, false)
	return true
end
-- ---------- 826 (battle readability, as Shenzhou aomChiLib)
--- Wait until the client has finished the earlier animations (place a blank hidden obstacle and remove it): avoids Unexpected animations state
function M.sync(server, battle)
	if not M.real(server) then return end
	local sp = LIBRARY:getSpellByName("aom-takamagahara:aomJapHud")
	if sp == nil then return end
	local arr = battle:getAllPossibleHexes(); local hex = nil
	for i = 1, arr:size() do local h = arr:at(i); if h:getX() == 0 and h:getY() == 0 then hex = h break end end
	if hex == nil then return end
	server:addObstacle(battle, { pos = hex, obstacleType = ENUM.ObstacleType.spellCreated, spell = sp, casterSpellPower = 1, spellLevel = 0, casterSide = ENUM.BattleSide.attacker,
		turnsRemaining = -1, hidden = true, passable = true, nativeVisible = false, trap = false, removeOnTrigger = false, minimalDamage = 0,
		appearSound = "", appearAnimation = "aom/jap/fx/blank.json", animation = "aom/jap/fx/blank.json", removalAnimation = "", customSize = { hex } })
	for _, o in ipairs(battle:getObstaclesOnPos(hex, false)) do
		local s = o:getSpell(); if s and s:getJsonKey() == "aom-takamagahara:aomJapHud" then server:removeObstacle(battle, o) end
	end
end
--- Full-screen animation (aom/jap/fx/scr<name>, 820×1012 image, the 800×556 battlefield at the top left; placed at hex (8,10) it covers the battlefield exactly; tool jp826_screens.py)
local SCRSND = { Tenson = "Shogun", UltAmaterasu = "Shield", UltTsukuyomi = "Moon", UltHachiman = "Shogun", UltTakemikazuchi = "Slash", UltAmenouzume = "Tree",
	UltInari = "Swamp", UltOkuninushi = "Gate", UltTakeminakata = "Hunt", UltRaijin = "Thunder", UltFujin = "Gust", UltWatatsumi = "Typhoon",
	Shitenno = "Kusanagi", Kuzunoha = "Moon", Yashiori = "Swamp", Masakado = "Slash", Kuniumi = "Typhoon", Hyakki = "Moon" }
function M.screen(server, battle, name)
	if not M.real(server) then return end
	M.sync(server, battle)
	local snd = SCRSND[name] and ("aom/jap/sp_aomJapGp" .. SCRSND[name] .. ".ogg") or ""
	local arr = battle:getAllPossibleHexes()
	for i = 1, arr:size() do
		local h = arr:at(i)
		if h:getX() == 8 and h:getY() == 10 then server:showBattleAnimation(battle, { { hex = h } }, "aom/jap/fx/scr" .. name .. ".json", snd, 1.0, false) return end
	end
end
--- Full-screen animation played only once per side (kept as bits in the hidden AOM_JAP_SCR_DONE on every stack of that side)
local SCRBIT = { Tenson = 1, Shitenno = 2, Kuzunoha = 4, Yashiori = 8, Masakado = 16, Ult = 32, Kuniumi = 64, Hyakki = 128 }
function M.screenOnce(server, battle, side, name)
	if not M.real(server) then return end
	local bit = SCRBIT[name] or SCRBIT[name:sub(1, 3)] or 0
	local units = battle:getUnitsIf(function(u) return not u:isTurret() and u:getSide() == side end)
	local v = 0
	for _, u in ipairs(units) do v = math.max(v, u:getBonusesValue({ type = "AOM_JAP_SCR_DONE" })) end
	if bit > 0 and math.floor(v / bit) % 2 == 1 then return end
	for _, u in ipairs(units) do
		M.drop(server, battle, u, "AOM_JAP_SCR_DONE")
		M.add(server, battle, u, { type = "AOM_JAP_SCR_DONE", val = v + bit, hidden = true })
	end
	M.screen(server, battle, name)
end
return M
