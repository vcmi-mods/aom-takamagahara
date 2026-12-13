-- Shared part of the Takamagahara god power spells (S7, as Shenzhou aomChiGpCommon).
--   Main god affinity: the main god of the caster's hero class (hidden AOM_JAP_GODN, inherited by the whole army: 1 Amaterasu, 2 Tsukuyomi, 3 Susanoo) is in the effect's "gods" list.
--     +25% damage, healing and summons come from the hero specialty's SPECIFIC_SPELL_DAMAGE; one more round for state and terrain effects is given here.
local M = {}

local function own(battle, side)
	return battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side end)
end
local function maxOf(units, t)
	local v = 0
	for _, u in ipairs(units) do v = math.max(v, u:getBonusesValue({ type = t })) end
	return v
end
M.own, M.maxOf = own, maxOf
function M.sideMax(battle, side, t) return maxOf(own(battle, side), t) end

function M.favoured(effect, mechanics)
	if not mechanics:getHeroCaster() or not effect.gods then return false end
	local g = maxOf(own(mechanics:getBattle(), mechanics:getCasterSide()), "AOM_JAP_GODN")
	for _, want in ipairs(effect.gods) do
		if want == g then return true end
	end
	return false
end
function M.extra(effect, mechanics) return M.favoured(effect, mechanics) and (effect.extraTurns or 1) or 0 end

--- filters: human human units (not myth units), ground cannot fly, nil not a war machine
function M.passes(filter, unit)
	if unit:hasBonuses({ type = "SIEGE_WEAPON" }) or unit:isTurret() then return false end
	if filter == "human" then return not unit:hasBonuses({ type = "AOM_JAP_MYTH" }) end
	if filter == "ground" then return not unit:hasBonuses({ type = "FLYING" }) end
	return true
end
function M.massTarget(effect, mechanics, which)
	local battle, side, out = mechanics:getBattle(), mechanics:getCasterSide(), {}
	for _, u in ipairs(battle:getUnitsIf(function(u)
		if not u:isAlive() or u:isGhost() then return false end
		if which == "own" and u:getSide() ~= side then return false end
		if which == "enemy" and u:getSide() == side then return false end
		return M.passes(effect.filter, u) and effect:isValidTarget(mechanics, u) and effect:isReceptive(mechanics, u)
	end)) do
		out[#out + 1] = { unit = u, hex = u:getPosition() }
	end
	return out
end

--- steps between two hexes (same algorithm as the engine's BattleHex::getDistance)
function M.distance(x1, y1, x2, y2)
	local a1, a2 = x1 + math.floor(y1 / 2), x2 + math.floor(y2 / 2)
	local dx, dy = a2 - a1, y2 - y1
	if (dx >= 0 and dy >= 0) or (dx < 0 and dy < 0) then return math.max(math.abs(dx), math.abs(dy)) end
	return math.abs(dx) + math.abs(dy)
end
--- steps from a stack to a hex (two-hex units: the closer hex)
function M.unitDistance(u, x, y)
	local hs, best = u:getHexes(), 99
	for i = 1, hs:size() do local h = hs:at(i); best = math.min(best, M.distance(h:getX(), h:getY(), x, y)) end
	return best
end
--- hexes within r steps around a hex (usable battlefield hexes)
function M.hexesAround(battle, x, y, r)
	local arr, out = battle:getAllPossibleHexes(), {}
	for i = 1, arr:size() do
		local h = arr:at(i)
		if h:isAvailable() and M.distance(h:getX(), h:getY(), x, y) <= r then out[#out + 1] = h end
	end
	return out
end
--- the hex for coordinates (searched in getAllPossibleHexes)
function M.hex(battle, x, y)
	local arr = battle:getAllPossibleHexes()
	for i = 1, arr:size() do local h = arr:at(i); if h:getX() == x and h:getY() == y then return h end end
	return nil
end
--- Effect multiplier of this god power: Sacred Gate (AOM_JAP_GATE on our stacks, +25%), Susanoo god power chain (AOM_JAP_GP_NEXT, next god power +30%),
--- Kotodama (AOM_JAP_YAN: +10/15/20% for a god power different from the last one; Wisdom link AOM_JAP_YAN_WIS: first god power of each battle +10%)
local GPIDX = { aomJapGpShield = 1, aomJapGpMoon = 2, aomJapGpKusanagi = 3, aomJapGpSwamp = 4, aomJapGpTree = 5, aomJapGpHunt = 6, aomJapGpShogun = 7,
	aomJapGpThunder = 8, aomJapGpGust = 9, aomJapGpSlash = 10, aomJapGpTyphoon = 11, aomJapGpGate = 12 }
function M.boost(mechanics)
	if not mechanics:getHeroCaster() then return 1 end
	local units = own(mechanics:getBattle(), mechanics:getCasterSide())
	local pct = maxOf(units, "AOM_JAP_GATE") + maxOf(units, "AOM_JAP_GP_NEXT")
	local key = (mechanics:getSpell():getJsonKey() or ""):gsub("^.*:", "")
	local last = maxOf(units, "AOM_JAP_GP_LAST")
	if last == 0 then pct = pct + maxOf(units, "AOM_JAP_YAN_WIS")
	elseif GPIDX[key] and GPIDX[key] ~= last then pct = pct + maxOf(units, "AOM_JAP_YAN") end
	return 1 + pct / 100
end
--- After a damage core effect, add the boosted part (the engine's damage ignores boost)
function M.topUp(mechanics, server, target)
	local b = M.boost(mechanics)
	if b <= 1 or not M.real(server) then return end
	local extra = math.floor(mechanics:applySpecificSpellBonus(mechanics:getEffectValue()) * (b - 1))
	if extra <= 0 then return end
	local battle = mechanics:getBattle()
	for _, d in ipairs(target) do
		local u = d.unit
		if u and u:isAlive() then server:damageUnit(battle, u, math.min(extra, u:getAvailableHealth())) end
	end
end
function M.real(server) return not server.describeChanges or server:describeChanges() end
function M.log(server, battle, line, strs, nums)
	server:appendLog(battle, { append = { "core.bonus.AOM_JAP_LOG.description." .. line }, replaceStrings = strs or {}, replaceNumbers = nums or {} })
end
--- hidden CHANGECHANCE_BOOST from Divination (changechanceskill): scales chances, up to 100
function M.boosted(unit, base)
	local ok, v = pcall(function() return unit:getBonusesValue({ type = "CHANGECHANCE_BOOST" }) end)
	if not ok or type(v) ~= "number" or v < 0 then v = 0 end
	return math.min(100, math.floor((base or 0) * (100 + v) / 100))
end
--- Kotodama: our hero cast a god power, the three systems move one step (real battle only); remember this god power for "different god powers in a row"
function M.advance(mechanics, server, again)
	if not mechanics:getHeroCaster() or not M.real(server) then return end
	local S = require("aom-takamagahara:combat/aomJapShinto")
	local key = (mechanics:getSpell():getJsonKey() or ""):gsub("^.*:", "")
	S.advance(server, mechanics:getBattle(), mechanics:getCasterSide(), key)
	require("aom-takamagahara:combat/aomJapUltimate").afterGodPower(server, mechanics:getBattle(), mechanics:getCasterSide(), key, again)      -- Okuninushi's Sacred Gate: again() makes this god power's effect happen once more
end
return M
