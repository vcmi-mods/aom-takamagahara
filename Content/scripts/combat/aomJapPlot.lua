-- Bonds of Takamagahara descended units (S11 batch 3): active when two descended units of the same main god are both on our side. addInfo.mode picks the pair, val is the value.
--   raiko  Four Heavenly Kings (Minamoto no Raiko, Sakata no Kintoki): at the start of each turn, both get Attack and Defense +val (this turn).
--   kuzu   Child of the Fox (Kuzunoha, Abe no Seimei): at the start of each turn, Seimei takes -val% damage and Kuzunoha gets Speed +2 (this turn).
--   susa   Yashiori Sake (Kushinadahime, Susanoo): at the start, Kushinadahime makes the enemy stack with the most total health drunk; it cannot act on round 1 (only triggered by Kushinadahime's stack).
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

local PAIR = { aomJapKagemasa = "aomJapAkari", aomJapAkari = "aomJapKagemasa", aomJapAzusa = "aomJapSeimei", aomJapSeimei = "aomJapAzusa",
	aomJapYasuko = "aomJapSusanoo", aomJapSusanoo = "aomJapYasuko" }
local function key(u) local k = u:getCreature():getJsonKey(); k = k:gsub("^.*:", ""); return (k:gsub("^kad%a+_aom_japanese_", "")) end      -- S13: kad shrunk versions and downgraded states are paired by their original unit
local function partner(battle, unit)
	local want = PAIR[key(unit)]
	if want == nil then return nil end
	for _, v in ipairs(battle:getUnitsIf(function(v) return v:isAlive() and not v:isGhost() and v:getSide() == unit:getSide() and v:unitID() ~= unit:unitID() end)) do
		if key(v) == want then return v end
	end
	return nil
end

local function round(self, server, battle, unit)
	if not unit:isAlive() or unit:isGhost() then return end
	local m = self.mode
	if m ~= "raiko" and m ~= "kuzu" then return end
	for _, t in ipairs({ "aomJapPlotRaiko", "aomJapPlotRaikoDef", "aomJapPlotMark", "aomJapPlotKuzu", "aomJapPlotKuzuSpd" }) do G.dropTag(server, battle, unit, t) end      -- Do not repeat when both the battle start and round 1 trigger
	if partner(battle, unit) == nil then return end
	local k = key(unit)
	if m == "raiko" then
		local v = self.val or 3
		G.add(server, battle, unit, { type = "PRIMARY_SKILL", subtype = "primarySkill.attack", val = v, turns = 1, tag = "aomJapPlotRaiko" })
		G.add(server, battle, unit, { type = "PRIMARY_SKILL", subtype = "primarySkill.defence", val = v, turns = 1, tag = "aomJapPlotRaikoDef" })
		G.add(server, battle, unit, { type = "AOM_JAP_PLOT", val = 1, turns = 1, tag = "aomJapPlotMark" })
		if k == "aomJapKagemasa" and G.real(server) then G.screenOnce(server, battle, unit:getSide(), "Shitenno"); G.log(server, battle, 91, {}, { v }) end      -- 2026-12-13 (QA14): no battle log during AI simulation
	elseif k == "aomJapSeimei" then
		G.add(server, battle, unit, { type = "GENERAL_DAMAGE_REDUCTION", subtype = "damageTypeAll", val = self.val or 30, turns = 1, tag = "aomJapPlotKuzu" })
		G.add(server, battle, unit, { type = "AOM_JAP_PLOT", val = 2, turns = 1, tag = "aomJapPlotMark" })
	elseif k == "aomJapAzusa" then
		G.add(server, battle, unit, { type = "STACKS_SPEED", val = 2, turns = 1, tag = "aomJapPlotKuzuSpd" })
		G.add(server, battle, unit, { type = "AOM_JAP_PLOT", val = 2, turns = 1, tag = "aomJapPlotMark" })
		if G.real(server) then G.screenOnce(server, battle, unit:getSide(), "Kuzunoha"); G.log(server, battle, 92, {}, {}) end      -- 2026-12-13 (QA14): no battle log during AI simulation
	end
	if G.real(server) then server:refreshBattleUnits(battle) end      -- 2026-12-13 (QA14): no refresh during AI simulation
end

function Script:onRoundStart(server, battle, unit) round(self, server, battle, unit) end

--- No onRoundStart on round 1 (the engine goes straight into round 1 at battle start): run once at the start
function Script:onBattleStart(server, battle, unit)
	if self.mode ~= "susa" then return round(self, server, battle, unit) end
	if key(unit) ~= "aomJapYasuko" or not unit:isAlive() then return end
	if partner(battle, unit) == nil then return end
	local best = nil
	for _, v in ipairs(battle:getUnitsIf(function(v) return G.foe(battle, unit, v) and not v:isTurret() and not v:hasBonuses({ type = "SIEGE_WEAPON" }) and v:isLiving() end)) do
		if best == nil or v:getAvailableHealth() > best:getAvailableHealth() then best = v end
	end
	if best == nil then return end
	G.screenOnce(server, battle, unit:getSide(), "Yashiori")
	G.add(server, battle, best, { type = "NOT_ACTIVE", val = 0, turns = 1, hidden = true, tag = "aomJapPlotSusa" })
	G.add(server, battle, best, { type = "NO_RETALIATION", val = 0, turns = 1, hidden = true, tag = "aomJapPlotSusa" })      -- S14: drunk units cannot retaliate
	G.add(server, battle, best, { type = "AOM_JAP_DRUNK", val = 1, turns = 1, tag = "aomJapPlotSusaMark" })
	G.anim(server, battle, { best }, G.FX.terror, true)
	G.tint(server, battle, best, "drunk")      -- 832: tint the whole stack when hit
	server:refreshBattleUnits(battle)
	G.log(server, battle, 93, { G.name(best) }, {})
end
return Script
