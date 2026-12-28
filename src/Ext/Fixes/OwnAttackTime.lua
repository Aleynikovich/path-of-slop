-- Path of Slop #90
--
-- Module: OwnAttackTime
-- A skill whose gem says "Attack Time: 2.67 sec" (Worldcutter: "This Skill has its own Attack time") attacks at that
-- time, not at the weapon's. PoB's data has it as each level's attackTime, in milliseconds. PoB reads that in its
-- off-hand pass only (Modules/CalcOffence.lua, "if skillData.attackTime"), which is right for shield skills, so a
-- skill that attacks with the main hand was calculated at the weapon's speed: Supercharged Slam, Worldcutter,
-- Perfect Draw, Voltaic Barrier, Liberator's Chariot, Redirection and Parry with a two-handed sword.
--
-- PoB's own way for a skill with its own time is the skill's cast time with castTimeOverridesAttackTime, which the
-- stat cast_time_overrides_attack_duration gives Conductive Runes. This gives those skills both. Modules/Data.lua
-- calls it through Fixes.SkillsLoaded, after the skill files load and before it works through them; the skill files
-- themselves are generated and not edited.
--
-- The gems' times were checked on poe2db.tw; the list is in spec/System/TestSlopFix90_spec.lua, which also fails
-- when a new export gives another skill an attackTime, so that skill's gem gets checked too.
--
-- Take it out, with Fixes.SkillsLoaded and its line in Data.lua if nothing else uses them, when upstream reads
-- attackTime for the main hand too or its export gives these skills their own time: the spec's calculations then
-- pass without it.
--

-- The attack time, in milliseconds, of a skill that has its own and attacks with the main hand.
-- Left as they are: skills that attack with the shield or with the weapon in the off hand (Shield Charge, Raise
-- Shield, Shield Throw, Parry with a buckler or an off-hand dagger or sword), supports, and triggered skills, which
-- aren't used at an attack rate (Caltrops, whose attackTime is 1).
local function ownMainHandAttackTime(grantedEffect)
	local types = grantedEffect.skillTypes or { }
	if grantedEffect.support or not types[SkillType.Attack] or types[SkillType.Triggered] then
		return
	end
	if types[SkillType.ShieldSkill] or types[SkillType.OnlyGrantedFromOffhand] then
		return
	end
	for _, statSet in ipairs(grantedEffect.statSets or { }) do
		if statSet.baseFlags and statSet.baseFlags.shieldAttack then
			return
		end
	end
	-- The same at every level in the data: the lowest level's
	local lowest
	for index, level in pairs(grantedEffect.levels or { }) do
		if level.attackTime and (not lowest or index < lowest) then
			lowest = index
		end
	end
	return lowest and grantedEffect.levels[lowest].attackTime
end

-- skills: data.skills as the skill files wrote it. skill: the helper they make skill data mods with.
return function(skills, skill)
	for _, grantedEffect in pairs(skills) do
		local attackTime = ownMainHandAttackTime(grantedEffect)
		if attackTime then
			grantedEffect.castTime = attackTime / 1000
			-- The time is the skill's, so every stat set gets it. Each gets its own mod: PoB writes the skill's name
			-- into each as it works through them.
			for _, statSet in ipairs(grantedEffect.statSets or { }) do
				statSet.baseMods = statSet.baseMods or { }
				table.insert(statSet.baseMods, skill("castTimeOverridesAttackTime", true))
			end
		end
	end
end
