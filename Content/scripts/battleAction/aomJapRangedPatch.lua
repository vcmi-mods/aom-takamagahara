local Script = setmetatable({}, {__index = Base})
Script.__index = Script
--- Takamagahara: patch of the engine's shooting action - after a Yabusame Rider uses Shoot and Move it cannot shoot again this turn
function Script:isAvailable(battle, unit, option)
	if unit:hasBonuses({ type = "AOM_JAP_SHOT_DONE" }) then return false end
	return Base.isAvailable(self, battle, unit, option)
end
function Script:validate(battle, action, problem)
	if action.actor:hasBonuses({ type = "AOM_JAP_SHOT_DONE" }) then
		self:addProblem(problem, "core.bonus.AOM_JAP_SKIRMISH.description.1")
		return false
	end
	return Base.validate(self, battle, action, problem)
end
return Script
