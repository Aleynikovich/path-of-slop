-- Path of Slop #62
--
-- Module: Melee1_0
-- What Path of Exile 2 1.0 changed in Mace, Spear and Quarterstaff skills that PoB's 1.0 data (PoB 0.26.0) has as a
-- stat, but doesn't calculate: a stat 1.0 added or renamed has no stat map, so it changes nothing. Each part below
-- quotes the text it comes from. The numbers stay in PoB's data.
--
-- Modules/Data.lua calls this through Fixes.SkillsLoaded, after the skill files load and before it works through them.
-- The skill files are generated and not edited.
--
-- Take a part out when upstream maps the same stat: spec/System/TestSlopFix62_spec.lua then passes without it. Take the
-- file out with its line in Fixes.lua when it is empty.
--

-- A stat every stat set of the skill has the same way: each gets its own map, as PoB writes the skill's name into the
-- mods as it works through them. A stat upstream has mapped by now keeps upstream's map.
local function addStatMap(grantedEffect, stat, makeMap)
	for _, statSet in ipairs(grantedEffect.statSets) do
		statSet.statMap = statSet.statMap or { }
		statSet.statMap[stat] = statSet.statMap[stat] or makeMap()
	end
end

local function constantStat(statSet, name)
	for _, stat in ipairs(statSet.constantStats) do
		if stat[1] == name then
			return stat[2]
		end
	end
end

-- skills: data.skills as the skill files wrote it. mod, flag: the helpers they make their mods with.
return function(skills, mod, flag)
	-- Supercharged Slam: quality gives "+1 to maximum stages" through a stat of its own in 1.0
	addStatMap(skills.SuperchargedSlamPlayer, "channelled_slam_max_stages_from_quality", function()
		return { mod("Multiplier:SuperchargedSlamMaxStages", "BASE", nil) }
	end)

	-- Molten Blast: "Ignite inflicted by this Skill also Breaks Armour equal to 50% of Ignite Damage" (1.0.0 patch
	-- notes). Like PoB's other stats that Break Armour for a share of damage, it lets the skill Break Armour; how much
	-- isn't calculated.
	addStatMap(skills.MoltenBlastPlayer, "armour_break_for_%_of_ignite_damage_over_ignite_duration", function()
		return { flag("Condition:CanArmourBreak", { type = "GlobalEffect", effectType = "Buff", effectName = "ArmourBreak" }) }
	end)

	-- Rake and Tasalio's Charge: "Deals up to 100% more Damage, based on the distance travelled". Rake's quality adds to
	-- the same stat ("up to an additional 40% more" at 20%). PoB's map for Rake is for a stat its data doesn't have
	-- (base_dash_additional_damage_from_distance_+%_final); this is that map, for the one it has: nothing at 0 distance,
	-- all of it at the 5 metre dash range. The distance is the Configuration's "Distance to enemy".
	for _, skillId in ipairs({ "RakePlayer", "TasaliosChargePlayer" }) do
		addStatMap(skills[skillId], "base_additional_damage_from_distance_+%_final", function()
			return { mod("Damage", "MORE", nil, 0, 0, { type = "DistanceRamp", ramp = { { 0, 0 }, { 50, 1 } } }) }
		end)
	end

	-- Whirlwind Lance: "Whirlwind now deals Projectile Damage instead of Melee Damage" (1.0.0 patch notes). The data gives
	-- the Whirlwind base_is_projectile, but its flags still say melee.
	local whirlwind = skills.WhirlwindLancePlayer.statSets[2]
	whirlwind.baseFlags.melee = nil
	whirlwind.baseFlags.projectile = true

	-- Glacial Cascade: "Consumes Freeze on enemies to deal (250-345)% more Damage" (gem levels 1 to 20). 1.0 has one stat
	-- for it, where 0.x had one for Unique enemies and one for the others, which are the two PoB maps.
	addStatMap(skills.GlacialCascadePlayer, "active_skill_consume_enemy_freeze_to_gain_damage_+%_final", function()
		return { mod("Damage", "MORE", nil, 0, 0, { type = "ActorCondition", actor = "enemy", var = "Frozen" }) }
	end)

	-- Flicker Strike: "Fixed a bug where Flicker Strike described its additional strikes as having 285% more attack speed,
	-- when they actually had 185%" (1.0.0 patch notes). PoB's data has 185, but its function for the skill has the 285%
	-- written in. This is the same function with the data's number.
	local flicker = skills.FlickerStrikePlayer
	local repeatSpeed = 1 + constantStat(flicker.statSets[1], "flicker_strike_repeat_attack_speed_+%_final") / 100
	flicker.preDamageFunc = function(activeSkill, output, breakdown)
		local additionalStrikes = activeSkill.skillModList:Sum("BASE", activeSkill.skillCfg, "AdditionalFlickersPerPowerCharge")
		activeSkill.skillData.averageBurstHits = 1 + additionalStrikes
		-- Only the additional strikes are faster, so average it over the whole sequence
		if additionalStrikes > 0 then
			local averageMore = (1 + additionalStrikes) / (1 + additionalStrikes / repeatSpeed)
			activeSkill.skillModList:NewMod("Speed", "MORE", (averageMore - 1) * 100, "Flicker Strike additional strikes", ModFlag.Attack)
		end
	end
end
