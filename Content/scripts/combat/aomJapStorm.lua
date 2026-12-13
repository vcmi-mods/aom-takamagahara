-- Ame-no-Murakumo (Murakumo Orochi): after an active melee attack, the other enemies around the main target take val% of this hit as storm damage (air; air-immune units are unaffected).
local Base = require("battleEvent/battleEvent")
local G = require("aom-takamagahara:combat/aomJapLib")
local Script = setmetatable({}, {__index = Base})
Script.__index = Script

function Script:onAfterAttack(server, battle, unit, other, payload)
	if not G.first(payload) or payload.ranged or not unit:isAlive() then return end
	local main = payload.targets[1]
	if not main or not main.unit or (main.damage or 0) <= 0 then return end
	local seen = { [unit:unitID()] = true }
	for _, t in ipairs(payload.targets) do if t.unit then seen[t.unit:unitID()] = true end end
	local hp = math.max(1, math.floor(main.damage * (self.val or 30) / 100))
	local hits = G.around(battle, main.unit, function(v) return G.foe(battle, unit, v) and not seen[v:unitID()] and not v:isInvincible() and not G.immune(v, "air") end)
	if #hits == 0 then return end
	local list = {}
	for _, v in ipairs(hits) do list[#list + 1] = { u = v, hp = hp } end
	G.anim(server, battle, hits, G.FX.storm, true)
	local total = G.hurt(server, battle, list)
	server:refreshBattleUnits(battle)
	if total > 0 then G.log(server, battle, 10, { G.name(unit) }, { #hits, total }) end
end
return Script
