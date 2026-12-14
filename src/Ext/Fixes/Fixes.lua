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

return Fixes
