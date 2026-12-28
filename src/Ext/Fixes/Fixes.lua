-- Path of Slop
--
-- Module: Fixes
-- The fork's own fixes to PoB's calculations and data, one per issue (AGENTS.md rule 2). Each fix is a file in
-- this folder that says at its top which issue it is for and when to take it out; its spec is
-- spec/System/TestSlopFix<issue>_spec.lua.
--
-- Upstream files call in here, with one line marked "-- Path of Slop #<issue>" (the issue that added the line).
-- There is one function below for each place they call from, and it runs the fixes for that place. A new fix for a
-- place that has a function goes into it; upstream code isn't touched again.
--
local Fixes = { }

-- Modules/Main.lua, when it has loaded Data/ModCache.lua into the mod parser's cache. cache has, for every line
-- upstream's parser has met, { the mods it made, the text it left over }.
function Fixes.ModCacheLoaded(cache)
	LoadModule("Ext/Fixes/ModCacheLines")(cache) -- #104
end

-- Modules/Data.lua, when it has loaded the skill files (Data/Skills/*.lua) and before it works through them (mod
-- sources, stat maps). skills is data.skills, by granted effect id, as the files wrote it. mod, flag and skill are
-- the helpers the skill files make their mods with.
function Fixes.SkillsLoaded(skills, mod, flag, skill)
	LoadModule("Ext/Fixes/OwnAttackTime")(skills, skill) -- #90
end

return Fixes
