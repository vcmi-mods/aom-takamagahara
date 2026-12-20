-- God powers that blast an area around a hex (Takamagahara S7): core damage, hits enemies on this hex and within "radius" hexes; the centre stack (alive, single-hex) is pushed back "push" hexes (away from the caster's side).
--   Kusanagi Sword: radius 1, push 2
local Base = require("spells/damage")
local Sac = require("spells/aomJapGpCommon")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function aimOf(aimPoint)
	for _, d in ipairs(aimPoint or {}) do
		if d.hex and d.hex:isValid() then return d.hex end
	end
	return nil
end
function Script:isValidTarget(mechanics, unit)
	if not Sac.passes(nil, unit) then return false end
	return Base.isValidTarget(self, mechanics, unit)
end
function Script:transformTarget(mechanics, aimPoint, spellTarget)
	local hex = aimOf(aimPoint)
	if hex == nil then return Base.transformTarget(self, mechanics, aimPoint, spellTarget) end
	local battle, side, out = mechanics:getBattle(), mechanics:getCasterSide(), {}
	local r = self.radius or 1
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() ~= side and Sac.passes(nil, u) end)) do
		local dd = Sac.unitDistance(u, hex:getX(), hex:getY())
		if dd == 0 then table.insert(out, 1, { unit = u, hex = u:getPosition() })      -- The centre stack comes first (apply can only recognise it from the targets)
		elseif dd <= r then out[#out + 1] = { unit = u, hex = u:getPosition() } end
	end
	if #out == 0 then out[1] = { hex = hex } end      -- 828: leave a landing point even when nothing is hit (apply plays the animation there and writes a log line)
	self._x, self._y = hex:getX(), hex:getY()
	return out
end
function Script:applicableTarget(mechanics, problem, target) return true end

function Script:apply(mechanics, server, target)
	local units = {}
	for _, d in ipairs(target) do if d.unit then units[#units + 1] = d end end
	if #units == 0 then      -- 828: landed on empty ground (nothing was shown before, as if it was not cast)
		if Sac.real(server) then
			local h = target[1] and target[1].hex
			if h and self.missFx then server:showBattleAnimation(mechanics:getBattle(), { { hex = h } }, self.missFx, "", 1.0, false) end
			Sac.log(server, mechanics:getBattle(), self.missLog or 67, {}, {})
		end
		return
	end
	target = units
	Base.apply(self, mechanics, server, target)
	Sac.topUp(mechanics, server, target)
	if not Sac.real(server) or #target == 0 then return end
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local dir = side == ENUM.BattleSide.attacker and 1 or -1
	local pushed = 0
	for _, d in ipairs(target) do
		local v = d.unit
		if v and v:isAlive() and d == target[1] and not v:getCreature():isDoubleWide() and not v:isInvincible() then
			local best = nil
			local p = v:getPosition()
			for k = 1, (self.push or 2) do
				local h = Sac.hex(battle, p:getX() + dir * k, p:getY())
				if h == nil or not h:isAvailable() or battle:getUnitByPos(h, true) ~= nil or not battle:isAccessibleForUnit(v, h) then break end
				best = h
			end
			if best then server:moveUnit(battle, v, best, true); pushed = pushed + 1 end
		end
	end
	server:refreshBattleUnits(battle)
	Sac.log(server, battle, self.log or 60, {}, { #target, pushed })
	Sac.advance(mechanics, server, function() Base.apply(self, mechanics, server, target); Sac.topUp(mechanics, server, target) end)
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
--- Texts copy the engine defaults: on a unit "Cast X on Y" (core.genrltxt.27), when it cannot be cast "Select spell target" (23); on a hex "Cast X" (26); damage and healing estimates are appended as usual.
local HOVER_CURSOR = {
	["aom-takamagahara:aomJapGpKusanagi"] = { "aomJapCursorStrike", "location" },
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
