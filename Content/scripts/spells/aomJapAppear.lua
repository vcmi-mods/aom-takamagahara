-- Sudden Appearance (Umibozu, Umi-nyudo): the Umibozu rises from under the water and teleports to the empty hex that reaches the most enemies (no target to choose: the AI only uses creature spells without a target),
-- then hits every enemy around its new place once (average damage × count × pct%, adjusted by the attack-defense difference). Once per battle (CASTS 1). As Shenzhou's Lightning Strike aomChiFlash.
-- damage first, move last (code after the move in a spell effect does not run, see the Egyptian carry).
local Base = require("spells/spellEffect")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local function foesAt(battle, me, h)
	local out = {}
	for _, v in ipairs(battle:getUnitsIf(function(v) return G.foe(battle, me, v) and not v:isTurret() and not v:isInvincible() end)) do
		local vh, near = v:getHexes(), 99
		for i = 1, vh:size() do near = math.min(near, G.hexDist(vh:at(i), h)) end
		if near == 1 then out[#out + 1] = v end
	end
	return out
end
local function spot(battle, me)      -- the empty hex with most enemies around (ties: more total health, then closer)
	local best, bs, bd = nil, 0, 999
	local arr = battle:getAllPossibleHexes()
	for i = 1, arr:size() do
		local h = arr:at(i)
		if h:isValid() and h:isAvailable() and battle:getUnitByPos(h, true) == nil and battle:isAccessibleForUnit(me, h) then
			local f = foesAt(battle, me, h)
			if #f > 0 then
				local sc = #f * 100000
				for _, v in ipairs(f) do sc = sc + math.min(99999, v:getAvailableHealth()) / #f end
				local d = G.hexDist(h, me:getPosition())
				if sc > bs or (sc == bs and d < bd) then best, bs, bd = h, sc, d end
			end
		end
	end
	return best
end
function Script:applicableGeneral(mechanics, problem)
	local me = mechanics:getUnitCaster()
	if me == nil then return false end
	return spot(mechanics:getBattle(), me) ~= nil
end
function Script:applicableTarget(mechanics, problem, target) return true end
function Script:apply(mechanics, server, target)
	local battle, me = mechanics:getBattle(), mechanics:getUnitCaster()
	if me == nil then return end
	local h = spot(battle, me)
	if h == nil then return end
	local hits, us = {}, foesAt(battle, me, h)
	for _, v in ipairs(us) do hits[#hits + 1] = { u = v, hp = G.strike(me, v, self.pct or 70) } end
	G.anim(server, battle, us, G.FX.appear, true)
	local total = G.hurt(server, battle, hits)
	G.log(server, battle, 4, { G.name(me) }, { #hits, total })
	if not G.real(server) then return end      -- AI simulation: damage only
	server:moveUnit(battle, me, h, true)
end

--- Cursor and status bar text while choosing a target: engine default (checklist section 11, "hover while choosing a target")
function Script:describeTargetStep(mechanics, partialTarget, hoveredHex)
	return nil
end

return Script
