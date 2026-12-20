-- The island of the Spear of Kuniumi (828): a copy of the engine's core:obstacle (scripts/spells/obstacle.lua), with one change:
-- the obstacle picture is anchored not on the clicked hex but "one hex south-west, then one hex west" (the same as the radius 1 anchor of aomJapGpZone),
-- because the client aligns the bottom-left of the obstacle picture with the bottom-left of the anchor hex; the island (centre plus six hexes around) reaches one hex further left and down, so anchored on the centre it would sit too far up and right (Yu 12-12 "the obstacle does not seem to be on the hexes").
-- "anchor": list of directions (default {"BL","L"}); falls back to the centre hex when out of bounds. The blocked hexes (customSize) are unchanged.
local Base = require("spells/spellEffect")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local DIRECTION_METHOD =
{
	TL = "copyToNorthWest",
	TR = "copyToNorthEast",
	R  = "copyToEast",
	BR = "copyToSouthEast",
	BL = "copyToSouthWest",
	L  = "copyToWest",
}

local function applyShape(hex, shape)
	local result = hex
	if shape == nil then return result end
	for _, dir in ipairs(shape) do
		local method = DIRECTION_METHOD[dir]
		if method then
			result = result[method](result)
		end
	end
	return result
end

local function sideOptions(self, side)
	if side == ENUM.BattleSide.attacker then
		return self.attacker or {}
	end
	return self.defender or {}
end

local function otherSide(side)
	if side == ENUM.BattleSide.attacker then return ENUM.BattleSide.defender end
	return ENUM.BattleSide.attacker
end

local function shapesFor(opts)
	local shapes = opts.shape
	if shapes == nil or #shapes == 0 then return { {} } end
	return shapes
end

local function rangesFor(opts)
	local ranges = opts.range
	if ranges == nil or #ranges == 0 then return { {} } end
	return ranges
end

local function isHexAvailable(battle, hex, mustBeClear)
	if not hex:isAvailable() then return false end
	if not mustBeClear then return true end

	if battle:getUnitByPos(hex, true) ~= nil then return false end

	for _, o in ipairs(battle:getObstaclesOnPos(hex, false)) do
		if o:getObstacleType() ~= ENUM.ObstacleType.moat then
			return false
		end
	end

	if battle:hasFortifications() then
		local part = battle:hexToWallPart(hex)
		if part == ENUM.WallPart.invalid then return true end
		if part == ENUM.WallPart.indestructiblePart or part == ENUM.WallPart.indestructibleGate then return false end
		if part == ENUM.WallPart.bottomTower or part == ENUM.WallPart.upperTower then return false end
		if battle:getWallState(part) ~= nil and battle:getWallState(part) > 0 then return false end
	end
	return true
end

function Script:applicableGeneral(mechanics, problem)
	if self.hidden and self.hideNative then
		local battle = mechanics:getBattle()
		if battle:hasNativeStack(otherSide(mechanics:getCasterSide())) then
			problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
			return false
		end
	end
	return true
end

local function noRoomToPlace(mechanics, problem)
	problem:addStandard(mechanics, ENUM.SpellCastProblem.noAppropriateTarget)
	return false
end

function Script:applicableTarget(mechanics, problem, target)
	if mechanics:isMassive() then return true end

	if #target == 0 then return noRoomToPlace(mechanics, problem) end

	local battle = mechanics:getBattle()
	local opts   = sideOptions(self, mechanics:getCasterSide())
	local shapes = shapesFor(opts)

	for _, dest in ipairs(target) do
		for _, shape in ipairs(shapes) do
			local hex = applyShape(dest.hex, shape)
			if not isHexAvailable(battle, hex, true) then
				return noRoomToPlace(mechanics, problem)
			end
		end
	end
	return true
end

function Script:transformTarget(mechanics, aimPoint, spellTarget)
	if mechanics:isMassive() then return {} end

	local opts   = sideOptions(self, mechanics:getCasterSide())
	local ranges = rangesFor(opts)

	local result = {}
	for _, dest in ipairs(spellTarget) do
		for _, range in ipairs(ranges) do
			local hex = applyShape(dest.hex, range)
			result[#result+1] = { hex = hex }
		end
	end
	return result
end

function Script:adjustAffectedHexes(mechanics, hexes, spellTarget)
	local transformed = self:transformTarget(mechanics, spellTarget, spellTarget)
	local opts   = sideOptions(self, mechanics:getCasterSide())
	local shapes = shapesFor(opts)
	for _, dest in ipairs(transformed) do
		for _, shape in ipairs(shapes) do
			local hex = applyShape(dest.hex, shape)
			if hex:isValid() then
				hexes:insert(hex)
			end
		end
	end
	return hexes
end

local function buildDescriptor(self, mechanics, side, hex, customSize)
	local spell = mechanics:getSpell()
	local opts  = sideOptions(self, side)
	return {
		pos              = hex,
		obstacleType     = ENUM.ObstacleType.spellCreated,
		spell            = spell,
		casterSpellPower = mechanics:getEffectPower(),
		spellLevel       = mechanics:getEffectLevel(),
		casterSide       = side,
		turnsRemaining   = self.turnsRemaining or -1,
		hidden           = self.hidden or false,
		passable         = self.passable or false,
		nativeVisible    = not (self.hideNative or false),
		trap             = self.trap or false,
		removeOnTrigger  = self.removeOnTrigger or false,
		trigger          = self.triggerAbility or "",
		appearSound      = opts.appearSound or "",
		appearAnimation  = opts.appearAnimation or "",
		animation        = opts.animation or "",
		removalAnimation = opts.removalAnimation or "",
		customSize       = customSize,
	}
end

-- Hexes for randomly placed patches (land mine, quicksand): H3 does not place them on hexes with dead units
local function collectAvailable(battle, hexes)
	local out = {}
	for _, hex in ipairs(hexes) do
		if isHexAvailable(battle, hex, true) and battle:getUnitByPos(hex, false) == nil then
			out[#out+1] = hex
		end
	end
	return out
end

local function hexesFromArray(arr)
	local list = {}
	for i = 1, arr:size() do
		list[#list+1] = arr:at(i)
	end
	return list
end

function Script:apply(mechanics, server, target)
	local battle    = mechanics:getBattle()
	local side      = mechanics:getCasterSide()
	local opts      = sideOptions(self, side)
	local shapes    = shapesFor(opts)
	local patchCount = self.patchCount or 0

	local destinations = {}

	if patchCount > 0 then
		local candidates
		if mechanics:isMassive() then
			candidates = hexesFromArray(battle:getAllPossibleHexes())
		else
			candidates = {}
			for _, dest in ipairs(target) do
				candidates[#candidates+1] = dest.hex
			end
		end

		local available = collectAvailable(battle, candidates)

		for i = #available, 2, -1 do
			local j = server:rngInt(1, i)
			available[i], available[j] = available[j], available[i]
		end

		local toPlace = math.min(patchCount, #available)
		for i = 1, toPlace do
			destinations[#destinations+1] = available[i]
		end
	else
		for _, dest in ipairs(target) do
			destinations[#destinations+1] = dest.hex
		end
	end

	for _, hex in ipairs(destinations) do
		local customSize = {}
		for _, shape in ipairs(shapes) do
			local shaped = applyShape(hex, shape)
			customSize[#customSize+1] = shaped
		end
		local pos = applyShape(hex, self.anchor or { "BL", "L" })
		if not pos:isValid() then pos = hex end
		local descriptor = buildDescriptor(self, mechanics, side, pos, customSize)
		server:addObstacle(battle, descriptor)
	end
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
--- Texts copy the engine defaults: on a unit "Cast X on Y" (core.genrltxt.27), when it cannot be cast "Select spell target" (23); on a hex "Cast X" (26); damage and healing estimates are appended as usual.
local HOVER_CURSOR = {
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
