-- Shared by the Night Parade of Demons (special spell of the Scroll of the Night Parade, round 853): rewritten from Atlantis lib/aomReturnLib.lua.
-- On cast (spells/aomJapHyakki.lua) two different stacks of outside yokai arrive at once, and our stacks record each stack's health budget (AOM_JAP_HYAKKI);
-- at the start of the next two turns (combat/aomJapHyakki.lua) one more stack arrives each; at the 3rd turn start after casting (dawn) they all leave.
-- Cast during the new moon phase (our AOM_JAP_MOON_PH is 1 or 5): each stack +50% health (Yu 12-12: still leaves at dawn). Only Takamagahara heroes (with AOM_JAP_GODN) can cast it.
local M = {}
local G = require("aom-takamagahara:combat/aomJapLib")

M.BUDGET, M.SEEN, M.TICK, M.PICK, M.USED = "AOM_JAP_HYAKKI", "AOM_JAP_HYAKKI_SEEN", "AOM_JAP_HYAKKI_TICK", "AOM_JAP_HYAKKI_PICK", "AOM_JAP_HYAKKI_USED"
M.LEFT = "AOM_JAP_HYAKKI_LEFT"      -- Visible status cell on the yokai: turns until dawn
M.ROUNDS = 3                        -- The casting turn counts as turn 1, they leave at the start of turn 4
M.SCREEN = "Hyakki"
-- Outside yokai (no bosses or human units; Kitsune are this town's summons) + Jorogumo and Kamaitachi, the base forms of the town's two myth lines (Yu 12-13, round 854)
M.POOL = {
	"aom-takamagahara:aomJapKappa", "aom-takamagahara:aomJapKitsune", "aom-takamagahara:aomJapTengu", "aom-takamagahara:aomJapYukiOnna",
	"aom-takamagahara:aomJapOni", "aom-takamagahara:aomJapWanyudo", "aom-takamagahara:aomJapOnmoraki", "aom-takamagahara:aomJapRaiju",
	"aom-takamagahara:aomJapJorogumo", "aom-takamagahara:aomJapKamaitachi"
}
M.TRIAL = "aom-takamagahara:aomJapOni"      -- AI simulation always estimates as Oni (no dice in simulations)

M.real = G.real

function M.own(battle, side, alive)
	return battle:getUnitsIf(function(u) return (not alive or (u:isAlive() and not u:isGhost())) and not u:isTurret() and u:getSide() == side end)
end
function M.sideMax(battle, side, t)
	local v = 0
	for _, u in ipairs(M.own(battle, side, false)) do v = math.max(v, u:getBonusesValue({ type = t })) end
	return v
end
--- write one numeric marker on a unit (removing the old one first)
function M.setValue(server, battle, unit, t, value, visible)
	G.drop(server, battle, unit, t)
	if value > 0 then G.add(server, battle, unit, { type = t, val = value, hidden = not visible }) end
end
--- New moon?: the moon phase system (Kannagara: Tsukuyomi, or the half set from Expert or the Floating Bridge of Heaven) is running and the phase is new moon
function M.newMoon(battle, side)
	local ph = M.sideMax(battle, side, "AOM_JAP_MOON_PH")
	return ph == 1 or ph == 5
end

--- Bring one stack: draw a kind from the yokai pool that has not come yet this battle (start over when all have come), total health budget, at least 1 unit. No arrival this turn when there is no empty hex.
--- left = turns left until dawn for this stack; tick = turn our side has been resolved up to (new yokai count from here)
function M.drop(server, battle, side, budget, left, tick)
	if budget <= 0 then return nil end
	local real = M.real(server)
	local name = M.TRIAL
	local pick = M.sideMax(battle, side, M.PICK)
	local idx = 0
	if real then
		local free = {}
		for i = 1, #M.POOL do if math.floor(pick / (2 ^ (i - 1))) % 2 == 0 then free[#free + 1] = i end end
		if #free == 0 then pick = 0; for i = 1, #M.POOL do free[i] = i end end
		idx = free[server:rngInt(1, #free)]
		name = M.POOL[idx]
	end
	local c = LIBRARY:getCreatureByName(name)
	if c == nil then return nil end
	local count = math.max(1, math.floor(budget / c:getMaxHealth()))
	local hex = battle:getAvailableHex(c, side)
	if hex == nil or not hex:isValid() then return nil end
	local born = real and G.birth(server, battle, c, side, hex)
	server:addUnit(battle, { count = count, type = c, side = side, position = hex, summoned = true })
	local u = battle:getUnitByPos(hex, true)
	if u == nil or not real then return u end
	if idx > 0 then
		for _, o in ipairs(M.own(battle, side, false)) do M.setValue(server, battle, o, M.PICK, pick + 2 ^ (idx - 1)) end
	end
	-- Newcomers also carry the per-turn resolution (so they can still leave at dawn when all our original stacks are dead); count from the previous turn so they are not taken as one more turn passed right away
	M.setValue(server, battle, u, M.BUDGET, budget)
	M.setValue(server, battle, u, M.USED, 1)
	M.setValue(server, battle, u, M.SEEN, math.max(0, tick - 1))
	M.setValue(server, battle, u, M.TICK, tick)
	M.setValue(server, battle, u, M.LEFT, left, true)
	server:addUnitBonus(battle, u, { type = "BATTLE_EVENT_TRIGGER", subtype = "aom-takamagahara:aomJapHyakki", val = 1, hidden = true, stacking = "aomJapHyakki",
		sourceType = ENUM.BonusSource.other, valueType = ENUM.BonusValueType.baseNumber, duration = ENUM.BonusDuration.oneBattle }, false)
	G.log(server, battle, 100, { c:getNameTextID(count) }, { count })
	if not born then
		server:showBattleAnimation(battle, { { unit = u } }, G.FX.appear, "", 1.0, false)
	end
	server:refreshBattleUnits(battle)
	return u
end

--- Dawn: all yokai summoned by our Night Parade of Demons leave
function M.dawn(server, battle, side)
	local list = battle:getUnitsIf(function(u) return u:isAlive() and u:getSide() == side and u:hasBonuses({ type = M.LEFT }) end)
	if M.real(server) and #list > 0 then
		local fx = {}
		for _, u in ipairs(list) do fx[#fx + 1] = { unit = u } end
		server:showBattleAnimation(battle, fx, "aom/jap/fx/stLeave.json", "", 1.0, false)
	end
	for _, u in ipairs(list) do server:removeUnit(battle, u) end
	if M.real(server) then G.log(server, battle, 102, {}, {}) end
end

return M
