-- Whole-row god powers (Takamagahara S7, rewritten from Shenzhou's Great Flood): core damage, click a hex and hit the enemies on that row (same horizontal line).
--   "from": true   only hits enemies between our side and the clicked hex (Divine Slash: split from our side to this hex); without it the whole row (Gale Strike)
--   "noFly": true  flying enemies are unaffected (Gale Strike)
--   "push": n      surviving single-hex enemies are pushed back n hexes (away from the caster's side)
--   "stun": n      surviving enemies are stunned for n turns (Divine Slash)
--   "log": battle log line number
local Base = require("spells/damage")
local Sac = require("spells/aomJapGpCommon")
local G = require("aom-takamagahara:combat/aomJapLib")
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
	if self.noFly and unit:hasBonuses({ type = "FLYING" }) then return false end
	return Base.isValidTarget(self, mechanics, unit)
end
function Script:transformTarget(mechanics, aimPoint, spellTarget)
	local hex = aimOf(aimPoint)
	if hex == nil then return Base.transformTarget(self, mechanics, aimPoint, spellTarget) end
	local battle, side, out = mechanics:getBattle(), mechanics:getCasterSide(), {}
	local att = side == ENUM.BattleSide.attacker
	for _, u in ipairs(battle:getUnitsIf(function(u) return u:isAlive() and not u:isGhost() and u:getSide() ~= side and Sac.passes(nil, u)
		and not (self.noFly and u:hasBonuses({ type = "FLYING" })) end)) do
		local hs, on = u:getHexes(), false
		for i = 1, hs:size() do
			local h = hs:at(i)
			if h:getY() == hex:getY() then
				if not self.from then on = true
				elseif att and h:getX() <= hex:getX() then on = true
				elseif (not att) and h:getX() >= hex:getX() then on = true end
			end
		end
		if on then out[#out + 1] = { unit = u, hex = u:getPosition() } end
	end
	if #out == 0 then out[1] = { hex = hex } end      -- 828: leave a landing point even when nothing is hit (apply plays the animation there and writes a log line)
	self._row = hex:getY()
	return out
end
function Script:applicableTarget(mechanics, problem, target) return true end

function Script:apply(mechanics, server, target)
	local units = {}
	for _, d in ipairs(target) do if d.unit then units[#units + 1] = d end end
	if #units == 0 then      -- 828: no enemy to hit on this row (nothing was shown before, as if it was not cast)
		if Sac.real(server) then
			local h = target[1] and target[1].hex
			if h and self.missFx then server:showBattleAnimation(mechanics:getBattle(), { { hex = h } }, self.missFx, "", 1.0, false) end
			Sac.log(server, mechanics:getBattle(), self.missLog or 68, {}, {})
		end
		return
	end
	target = units
	Base.apply(self, mechanics, server, target)
	Sac.topUp(mechanics, server, target)
	if not Sac.real(server) or #target == 0 then return end      -- (transformTarget and apply are not the same object, so the row can only be read from the targets)
	local battle, side = mechanics:getBattle(), mechanics:getCasterSide()
	local dir = side == ENUM.BattleSide.attacker and 1 or -1
	local pushed, stunned = 0, 0
	for _, d in ipairs(target) do
		local v = d.unit
		if v and v:isAlive() and not v:isInvincible() and not v:hasBonuses({ type = "SIEGE_WEAPON" }) then
			if (self.push or 0) > 0 and not v:getCreature():isDoubleWide() then
				local best = nil
				local p = v:getPosition()
				for k = 1, self.push do
					local h = Sac.hex(battle, p:getX() + dir * k, p:getY())
					if h == nil or not h:isAvailable() or battle:getUnitByPos(h, true) ~= nil or not battle:isAccessibleForUnit(v, h) then break end
					best = h
				end
				if best then server:moveUnit(battle, v, best, true); pushed = pushed + 1 end
			end
			if (self.stun or 0) > 0 then G.stun(server, battle, v, self.stun); stunned = stunned + 1 end
		end
	end
	server:refreshBattleUnits(battle)
	Sac.log(server, battle, self.log or 52, {}, { #target, (self.push or 0) > 0 and pushed or stunned })
	Sac.advance(mechanics, server, function() Base.apply(self, mechanics, server, target); Sac.topUp(mechanics, server, target) end)
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
--- Texts copy the engine defaults: on a unit "Cast X on Y" (core.genrltxt.27), when it cannot be cast "Select spell target" (23); on a hex "Cast X" (26); damage and healing estimates are appended as usual.
local HOVER_CURSOR = {
	["aom-takamagahara:aomJapGpGust"] = { "aomJapCursorSweep", "location" },
	["aom-takamagahara:aomJapGpSlash"] = { "aomJapCursorSweep", "location" },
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
