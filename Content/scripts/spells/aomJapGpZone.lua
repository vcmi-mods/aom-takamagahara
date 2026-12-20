-- Areas opened on the battlefield by Takamagahara god powers (S7, as Shenzhou aomChiGpZone): place an obstacle (the picture), then give every stack of the caster's side the hidden battle script
-- combat/aomJapGpZone (same stacking for the same cast), resolved once per turn start by the stack with the lowest ID.
--   kind  swamp    Kappa Swamp: swamp within radius hexes, enemy ground units Speed -2; each resolution a kappa drags one humanoid enemy stack into the water (val damage, cannot act this turn)
--         tree     Sacred Tree Spirit: a Sacred Tree stands on the target hex (blocks the way until the battle ends); our myth stacks within radius hexes revive with half their count when they die (once per stack)
--         thunder  Thunder Strike: rings of lightning spread outward (this hex and the ring around it on cast, one more ring each turn, hitting only the new ring); enemies on the ring take val air damage and are stunned for one turn
--         typhoon  Dragon Typhoon: typhoon radius 1→2→3 (one more ring each turn), enemies inside take val damage and are swept to empty hexes at the typhoon's edge
--         gate     Sacred Gate: a torii stands on the target hex (blocks the way until the battle ends); our stacks within radius hexes take -50% spell damage; god powers cast later this battle +25% effect
--   val = spell value (power × power + levelPower, with specialty and Kotodama); lasts "turns" turns, one more with main god affinity. Resolved once immediately on cast.
local Base = require("spells/spellEffect")
local Sac = require("spells/aomJapGpCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local SOLID = { tree = true, gate = true }
function Script:applicableGeneral(mechanics, problem) return true end
--- The Sacred Tree and the torii stand on empty hexes: when the clicked hex is taken, use the nearest empty hex (the AI mostly clicks on units)
local function freeNear(battle, hex)
	local function free(h) return h and h:isValid() and h:isAvailable() and battle:getUnitByPos(h, true) == nil and #battle:getObstaclesOnPos(h, false) == 0 end
	if free(hex) then return hex end
	for r = 1, 2 do
		for _, h in ipairs(Sac.hexesAround(battle, hex:getX(), hex:getY(), r)) do
			if Sac.distance(h:getX(), h:getY(), hex:getX(), hex:getY()) == r and free(h) then return h end
		end
	end
	return nil
end
function Script:applicableTarget(mechanics, problem, target)
	if not SOLID[self.kind] then return true end
	local battle = mechanics:getBattle()
	for _, dest in ipairs(target) do
		local h = dest.hex or (dest.unit and dest.unit:getPosition())
		if h and freeNear(battle, h) then return true end
	end
	problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
	return false
end

--- Picture anchor (as Shenzhou): an area of radius r is drawn on an image 132×r wide; the anchor is the centre moved r hexes south-west, then r hexes west (1 hex west when r = 0); the centre when out of bounds
local function anchor(hex, r)
	local a = hex
	if r <= 0 then a = a:copyToWest() else
		for i = 1, r do a = a:copyToSouthWest() end
		for i = 1, r do a = a:copyToWest() end
	end
	if a:isValid() then return a end
	return hex
end
Script.anchor = anchor
local function obstacle(server, battle, mechanics, side, pos, hexes, turns, opt)
	server:addObstacle(battle, {
		pos = pos, obstacleType = ENUM.ObstacleType.spellCreated, spell = mechanics:getSpell(),
		casterSpellPower = 1, spellLevel = 0, casterSide = side, turnsRemaining = turns,
		hidden = false, passable = opt.passable ~= false, nativeVisible = true, trap = false,
		removeOnTrigger = false, minimalDamage = 0, appearSound = "", appearAnimation = opt.appear or "", animation = opt.anim or "",
		removalAnimation = "", customSize = hexes })
end
Script.obstacle = obstacle

function Script:apply(mechanics, server, target)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local hex = nil
	for _, dest in ipairs(target) do
		if dest.hex and dest.hex:isValid() then hex = dest.hex break end
		if dest.unit then hex = dest.unit:getPosition() break end
	end
	if hex == nil then return end
	if SOLID[self.kind] then hex = freeNear(battle, hex); if hex == nil then return end end
	local val = math.floor(mechanics:applySpecificSpellBonus(mechanics:getEffectValue()) * Sac.boost(mechanics))
	local turns = (self.turns or 2) + Sac.extra(self, mechanics)
	if self.kind == "thunder" then turns = turns + Sac.sideMax(battle, side, "AOM_JAP_YAN_AIR") end      -- Kotodama + Air Magic: one more ring
	local real = Sac.real(server)
	local x, y = hex:getX(), hex:getY()
	local r = self.radius or 1
	if real then
		if SOLID[self.kind] then
			obstacle(server, battle, mechanics, side, anchor(hex, 0), { hex }, turns, { passable = false, anim = self.anim, appear = self.appear })
		elseif self.kind == "swamp" then
			obstacle(server, battle, mechanics, side, anchor(hex, r), Sac.hexesAround(battle, x, y, r), turns, { anim = self.anim, appear = self.appear })
		elseif self.kind == "typhoon" then
			obstacle(server, battle, mechanics, side, anchor(hex, 1), Sac.hexesAround(battle, x, y, 1), turns, { anim = self.anim, appear = self.appear })
		end
	end
	local tag = mechanics:getSpell():getJsonKey() .. "@" .. x .. "," .. y
	local info = { kind = self.kind, x = x, y = y, radius = r, animation = self.animation or "", left = turns, ring = 1, spell = mechanics:getSpell():getJsonKey() }
	local Z = require("aom-takamagahara:combat/aomJapGpZone")
	info.cast = true
	Z.settle(server, battle, side, info, val, real)      -- resolve once at once when cast (rounds not reduced)
	info.cast = nil
	if not real then      -- AI simulation: the Sacred Tree and the torii themselves deal no damage, so they are converted to a proxy value (kadAiProxy.creditSide)
		if SOLID[self.kind] then
			local P = require("lib/kadAiProxy")
			local v = 0
			for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() and Sac.unitDistance(u, x, y) <= r end)) do
				if self.kind == "gate" or u:hasBonuses({ type = "AOM_JAP_MYTH" }) then v = v + P.value(u) * u:getCount() * (self.kind == "tree" and 0.25 or 0.15) end
			end
			P.creditSide(server, battle, side, v)
		end
		return
	end
	Sac.advance(mechanics, server, function() Z.settle(server, battle, side, info, val, true) end)
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and not u:isTurret() end)) do
		server:addUnitBonus(battle, u, {
			type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapGpZone", val = val,
			duration = ENUM.BonusDuration.oneBattle, hidden = true, sourceType = ENUM.BonusSource.other, stacking = tag, addInfo = info
		}, true)
		if self.kind == "gate" then
			server:addUnitBonus(battle, u, { type = "AOM_JAP_GATE", val = 25, duration = ENUM.BonusDuration.oneBattle, hidden = true,
				sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, stacking = "aomJapGate" }, false)
		end
	end
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
--- Texts copy the engine defaults: on a unit "Cast X on Y" (core.genrltxt.27), when it cannot be cast "Select spell target" (23); on a hex "Cast X" (26); damage and healing estimates are appended as usual.
local HOVER_CURSOR = {
	["aom-takamagahara:aomJapGpSwamp"] = { "aomJapCursorPlace", "location" },
	["aom-takamagahara:aomJapGpTree"] = { "aomJapCursorPlace", "location" },
	["aom-takamagahara:aomJapGpGate"] = { "aomJapCursorPlace", "location" },
	["aom-takamagahara:aomJapGpThunder"] = { "aomJapCursorStrike", "location" },
	["aom-takamagahara:aomJapGpTyphoon"] = { "aomJapCursorStrike", "location" },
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
