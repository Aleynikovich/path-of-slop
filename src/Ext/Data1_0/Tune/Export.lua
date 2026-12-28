-- Path of Slop #58: what the 1.0 export needs so that every gem calculates without an error, and the stats 1.0 renamed
-- in many skills at once. Only that: numbers and mechanics of single skills belong to the per-weapon files after this
-- one.
-- Path of Slop #90: and the attack time of the skills that have their own, for all of them at once.

-- A skill whose gem says "Attack Time: 2.67 sec" (Worldcutter) attacks at that time, not at the weapon's. The export
-- has it as each level's attackTime, in milliseconds. PoB reads that for the off hand only (Modules/CalcOffence.lua),
-- which is how its shield skills use it, so a skill that attacks with the main hand was calculated at the weapon's
-- speed. Returns the attack time of such a skill, in milliseconds.
-- Left as they are: skills that attack with the shield or with the weapon in the off hand (Shield Charge, Raise
-- Shield, Shield Throw, Parry with a buckler or an off-hand dagger or sword), supports, and triggered skills, which
-- aren't used at an attack rate (Caltrops, whose attackTime is 1).
local function ownMainHandAttackTime(grantedEffect)
	local types = grantedEffect.skillTypes or { }
	if grantedEffect.support or not types[SkillType.Attack] or types[SkillType.Triggered] then
		return
	end
	if types[SkillType.ShieldSkill] or types[SkillType.RequiresShield] or types[SkillType.OnlyGrantedFromOffhand] then
		return
	end
	for _, statSet in ipairs(grantedEffect.statSets or { }) do
		if statSet.baseFlags and statSet.baseFlags.shieldAttack then
			return
		end
	end
	-- The same at every level in 1.0.0.1's data: the lowest level's
	local lowest
	for index, level in pairs(grantedEffect.levels or { }) do
		if level.attackTime and (not lowest or index < lowest) then
			lowest = index
		end
	end
	return lowest and grantedEffect.levels[lowest].attackTime
end

return {
	-- Stats 1.0 renamed that PoB's own stat map knows by their 0.x names. Mapped here once, for every skill that has
	-- them; the mappings are #63's, checked against vaal.tools there.
	statMap = function(statMap, mod, flag, skill)
		-- 0.x channel_end_duration_as_%_of_attack_time: Snipe, Perfect Strike and the other channelled skills
		statMap["channel_end_duration_as_%_of_use_time"] = {
			skill("channelPercentOfAttackTime", nil),
			div = 100,
		}
		-- 0.x base_skill_effect_duration, for the buffs of Barrage, Ice-Tipped Arrows, Emergency Reload, Echoing
		-- Strikes, Mantra of Destruction, Triskelion Cascade, Unleash and Viper Strike
		statMap["base_osm_duration"] = {
			skill("duration", nil),
			div = 1000,
		}
		-- 0.x display_fake_attack_hit_poison: the gas clouds of Gas Arrow, Gas Grenade and the others poison what is in
		-- them, and "a target cannot be affected by multiple Poisons from Gas Clouds at once"
		statMap["display_fake_attack_hit_gas_poison"] = {
			{ mod("PoisonChance", "BASE", nil, ModFlag.Attack), value = 100 },
			{ mod("PoisonStacks", "OVERRIDE", nil), value = 1 },
		}
		-- Incendiary Shot's ignites burn faster: a "more" multiplier, where 0.x's faster_burn_% was "increased"
		statMap["active_skill_faster_burn_%_final"] = {
			mod("IgniteFaster", "MORE", nil),
		}
	end,

	skills = function(skills, mod, flag, skill)
		-- Frozen Spite's Ice Fragments: 1.0 renamed the stat that sets the damage (10% of the enemy's maximum life, in
		-- the export). PoB's stat map knows the 0.x name only, so the explosion had no damage multiplier and the
		-- calculation failed.
		local iceFragments = skills["TriggeredSupportFrozenSpiteIceFragmentPlayer"]
		iceFragments.statSets[1].statMap["ice_fragments_%_enemy_maximum_life_dealt_as_secondary_cold_damage"] = {
			skill("corpseExplosionLifeMultiplier", nil),
			div = 100,
		}

		-- Bone Shrapnel Explosion: 1.0's data has no stat for the share of the target's life it deals, so the
		-- calculation failed. 1.0.0's patch notes change only its description ("not a functional change"), so it keeps
		-- the 25% PoB's 0.x data has, until #65 finds 1.0's number.
		table.insert(skills["TriggeredBoneShrapnelPlayer"].statSets[1].constantStats, { "support_bone_shrapnel_physical_damage_equal_to_%_monster_life", 25 })

		-- #90: main-hand skills with their own attack time (Supercharged Slam, Worldcutter, Perfect Draw, Voltaic
		-- Barrier, Liberator's Chariot, Parry with a two-handed sword). PoB's way for such a skill is its cast time
		-- with castTimeOverridesAttackTime, which is what the stat cast_time_overrides_attack_duration gives Conductive
		-- Runes. The attack time is the skill's, so every stat set gets it. Each gets its own mod: PoB writes the
		-- skill's name into each as it loads them.
		for _, grantedEffect in pairs(skills) do
			local attackTime = ownMainHandAttackTime(grantedEffect)
			if attackTime then
				grantedEffect.castTime = attackTime / 1000
				for _, statSet in ipairs(grantedEffect.statSets or { }) do
					statSet.baseMods = statSet.baseMods or { }
					table.insert(statSet.baseMods, skill("castTimeOverridesAttackTime", true))
				end
			end
		end
	end,
}
