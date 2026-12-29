-- Per-turn resolution of an area opened by a Takamagahara god power (see spells/aomJapGpZone.lua). Each area is resolved once, by the stack with the lowest ID that carries it;
-- the turns left are kept in addInfo.left and decrease by one after each resolution (the bonus is replaced); removed at 0. Thunder Strike and Dragon Typhoon keep their ring count in addInfo.ring.
local Base = require("battleEvent/battleEvent")
local Sac = require("spells/aomJapGpCommon")
local G = require("aom-takamagahara:combat/aomJapLib")
local P = require("aom-takamagahara:lib/kadAiProxy")      -- Precise bonus removal (checklist: does not also remove other markers of the same eight fields)
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function immune(u, school)
	return u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool." .. school }) or u:hasBonuses({ type = "SPELL_SCHOOL_IMMUNITY", subtype = "spellSchool.any" })
		or u:hasBonuses({ type = "NEGATIVE_EFFECTS_IMMUNITY", subtype = "spellSchool." .. school }) or u:hasBonuses({ type = "NEGATIVE_EFFECTS_IMMUNITY", subtype = "spellSchool.any" })
		or u:hasBonuses({ type = "LEVEL_SPELL_IMMUNITY" })
end
local function add(server, battle, u, b)
	b.valueType = b.valueType or ENUM.BonusValueType.baseNumber
	b.sourceType = ENUM.BonusSource.other
	b.duration = ENUM.BonusDuration.nTurns
	server:addUnitBonus(battle, u, b, false)
end
local function units(battle, pred)
	return battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and not u:isTurret() and pred(u) end)
end
local function hurt(server, battle, list, val, anim, real)
	local fx, n, total = {}, 0, 0
	for _, u in ipairs(list) do
		local d = math.min(val, u:getAvailableHealth())
		if d > 0 then fx[#fx + 1] = { unit = u }; total = total + d; n = n + 1 end
	end
	if real and #fx > 0 and anim ~= "" then server:showBattleAnimation(battle, fx, anim, "", 1.0, true) end
	for _, f in ipairs(fx) do server:damageUnit(battle, f.unit, math.min(val, f.unit:getAvailableHealth())) end
	return n, total
end

--- One resolution. info: kind x y radius animation ring left; real = real battle (AI simulation only computes values, no animation, no battle log)
function Script.settle(server, battle, side, info, val, real)
	local kind, x, y, r = info.kind, info.x, info.y, info.radius or 1
	local d = function(u) return Sac.unitDistance(u, x, y) end
	if kind == "swamp" then
		local foes = units(battle, function(u) return u:getSide() ~= side and d(u) <= r and not u:hasBonuses({ type = "FLYING" }) and not u:hasBonuses({ type = "SIEGE_WEAPON" }) end)
		for _, u in ipairs(foes) do add(server, battle, u, { type = "STACKS_SPEED", val = -2, turns = 1, stacking = "aomJapGpSwamp" }); if real then G.tint(server, battle, u, "swamp") end end      -- 832: units stuck in the swamp are tinted mud-coloured
		local pick = nil
		for _, u in ipairs(foes) do
			if G.human(battle, u) and not u:isInvincible() and not immune(u, "water") and (pick == nil or u:getAvailableHealth() > pick:getAvailableHealth()) then pick = u end
		end
		local n, total = 0, 0
		local pname = pick and G.name(pick)      -- 2026-12-13 (QA14): take the name before the damage
		if pick then
			n, total = hurt(server, battle, { pick }, val, info.animation, real)
			if pick:isAlive() then G.stun(server, battle, pick, 1, nil, info.fresh) end
		end
		if real then
			if #foes > 0 then      -- 826: when nobody was dragged, use a line without a name (an empty string would be read as a text ID and raise an error)
				if pick then Sac.log(server, battle, 61, { pname }, { #foes, total }) else Sac.log(server, battle, 66, {}, { #foes }) end
			elseif info.cast then Sac.log(server, battle, 76, {}, {}) end      -- 828
			server:refreshBattleUnits(battle)
		end
	elseif kind == "tree" then
		local nt = 0
		for _, u in ipairs(units(battle, function(u) return u:getSide() == side and d(u) <= r and G.myth(u) and not u:copy():isSummoned() and not u:hasBonuses({ type = "AOM_JAP_REBORN" }) end)) do
			add(server, battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapRebirth", val = val, turns = 1, stacking = "aomJapGpTree", hidden = true })
			add(server, battle, u, { type = "AOM_JAP_GP_TREE", val = val, turns = 1, stacking = "aomJapGpTreeMark" })
			nt = nt + 1
		end
		if real and info.cast then Sac.log(server, battle, 79, {}, { nt }) end      -- 828
	elseif kind == "thunder" then
		local ring = info.ring or 1
		local foes = units(battle, function(u)
			if u:getSide() == side or u:isInvincible() or u:hasBonuses({ type = "SIEGE_WEAPON" }) or immune(u, "air") then return false end
			local dd = d(u)
			if ring <= 1 then return dd <= 1 end
			return dd == ring
		end)
		local n, total = hurt(server, battle, foes, val, info.animation, real)
		for _, u in ipairs(foes) do if u:isAlive() then G.stun(server, battle, u, 1, nil, info.fresh) end end
		if real then
			if n > 0 then Sac.log(server, battle, 62, {}, { ring, n, total })
			elseif info.cast then      -- 828: the first ring must be visible even when it hits nothing
				local h = Sac.hex(battle, x, y)
				if h and (info.animation or "") ~= "" then server:showBattleAnimation(battle, { { hex = h } }, info.animation, "", 1.0, false) end
				Sac.log(server, battle, 74, {}, {})
			end
			server:refreshBattleUnits(battle)
		end
	elseif kind == "typhoon" then
		local ring = info.ring or 1
		local foes = units(battle, function(u) return u:getSide() ~= side and d(u) <= ring and not u:isInvincible() and not u:hasBonuses({ type = "SIEGE_WEAPON" }) and not immune(u, "water") end)
		local n, total = hurt(server, battle, foes, val, info.animation, real)
		local moved = 0
		if real then
			local edge = {}
			for _, h in ipairs(Sac.hexesAround(battle, x, y, ring + 1)) do
				if Sac.distance(h:getX(), h:getY(), x, y) == ring + 1 and battle:getUnitByPos(h, true) == nil then edge[#edge + 1] = h end
			end
			for _, u in ipairs(foes) do
				if u:isAlive() and not u:getCreature():isDoubleWide() and #edge > 0 then
					local k = (u:unitID() + ring) % #edge + 1; local h = edge[k]
					if h:isAvailable() and battle:isAccessibleForUnit(u, h) and battle:getUnitByPos(h, true) == nil then
						server:moveUnit(battle, u, h, true); moved = moved + 1; table.remove(edge, k)
					end
				end
			end
			if n > 0 then Sac.log(server, battle, 63, {}, { n, total, moved }) elseif info.cast then Sac.log(server, battle, 75, {}, {}) end      -- 828
			server:refreshBattleUnits(battle)
		end
	elseif kind == "gate" then
		local ng = 0
		for _, u in ipairs(units(battle, function(u) return u:getSide() == side and d(u) <= r end)) do
			add(server, battle, u, { type = "SPELL_DAMAGE_REDUCTION", subtype = "spellSchool.any", val = 50, turns = 1, stacking = "aomJapGpGate" })
			ng = ng + 1
		end
		if real and info.cast then Sac.log(server, battle, 98, {}, { ng }) end      -- 828
		if real then server:refreshBattleUnits(battle) end
	end
end

local function myTag(unit, x, y)
	local found = nil
	unit:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b)
		local s = b:getStacking() or ""
		if s:match("@" .. x .. "," .. y .. "$") then found = s end
		return false
	end)
	return found
end

function Script:onRoundStart(server, battle, unit, other)
	if not unit:isAlive() then return end
	local x, y = self.x, self.y
	local tag = myTag(unit, x, y)
	if tag == nil then return end
	local side = unit:getSide()
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:unitID() < unit:unitID() end)) do
		if myTag(u, x, y) == tag then return end      -- not the leader
	end
	local info = { kind = self.kind, x = x, y = y, radius = self.radius or 1, animation = self.animation or "", left = self.left or 1, ring = self.ring or 1, spell = self.spell or "", fresh = true }
	local real = Sac.real(server)
	if info.kind == "thunder" or info.kind == "typhoon" then info.ring = info.ring + 1 end
	Script.settle(server, battle, side, info, self.val or 0, real)
	info.fresh = nil      -- only for this settlement; it is not one of the parameters written back below
	info.left = info.left - 1
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:getSide() == side end)) do
		local mine = u:getBonuses({ type = "BATTLE_EVENT_TRIGGER" }):filter(function(b) return b:getStacking() == tag end)
		if mine:size() > 0 then
			P.removeExact(server, battle, u, mine)
			if info.left > 0 and u:isAlive() then
				server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapGpZone", val = self.val or 0, duration = ENUM.BonusDuration.oneBattle, hidden = true,
					sourceType = ENUM.BonusSource.other, stacking = tag, addInfo = info }, true)
			end
		end
	end
end

return Script
