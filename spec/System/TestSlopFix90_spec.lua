-- Path of Slop #90: a skill with its own attack time ("Attack Time: 2.67 sec" on the gem) attacks at that time, not
-- at the weapon's. src/Ext/Fixes/OwnAttackTime.lua does it for every main-hand skill the data gives an attackTime.
-- Skills that attack with the shield or the off hand already did, and stay as they were.
describe("TestSlopFix90", function()
	-- Every skill PoB's data gives an attackTime, in milliseconds as the data has it.

	-- These attack with the main hand, so the fix gives them their own time. The gems' "Attack Time" on poe2db.tw,
	-- read on 28 December 2026: Supercharged Slam 0.85 sec, Worldcutter 2.67, Perfect Draw 1.50, Voltaic Barrier 0.75,
	-- Liberator's Chariot 0.50, Redirection 0.75, and Parry 0.75 (its sword version; poe2db has no page of its own for
	-- the two-handed one). Each with the lowest two-handed weapon it can use.
	local MAIN_HAND = {
		{ id = "SuperchargedSlamPlayer", name = "Supercharged Slam", attackTime = 850, weapon = "Felled Greatclub" },
		{ id = "WorldcutterPlayer", name = "Worldcutter", attackTime = 2666, weapon = "Corroded Longsword" },
		-- "Cooldown Time: 8.00 s": PoB shows no more uses per second than the cooldown allows
		{ id = "PerfectDrawPlayer", name = "Perfect Draw", attackTime = 1500, weapon = "Corroded Longsword", cooldown = true },
		{ id = "ParrySwordTwoHandPlayer", name = "Parry (two-handed sword)", attackTime = 750, weapon = "Corroded Longsword" },
		{ id = "VoltaicBarrierPlayer", name = "Voltaic Barrier", attackTime = 750, weapon = "Corroded Longsword" },
		{ id = "MountedChargePlayer", name = "Liberator's Chariot", attackTime = 500, weapon = "Corroded Longsword" },
		{ id = "RedirectionPlayer", name = "Redirection", attackTime = 750, weapon = "Wrapped Quarterstaff" },
	}
	-- These attack with the shield, or with the weapon in the off hand. PoB reads attackTime in its off-hand pass, so
	-- the fix leaves them alone.
	local OFF_HAND = {
		ResonatingShieldPlayer = 800,
		ShieldChargePlayer = 600,
		ShieldWallPlayer = 1000,
		ShieldThrowPlayer = 1000,
		ShieldBlockPlayer = 550,
		ParryPlayer = 750,
		ParryDaggerPlayer = 750,
		ParrySwordPlayer = 750,
		NightfallSoaringMidnightPlayer = 1000,
		NightfallEmbraceTheFallPlayer = 1500,
	}
	-- Caltrops and its support: triggered, not used at an attack rate
	local TRIGGERED = {
		SupportCaltropsPlayer = 1,
		TriggeredCaltropsPlayer = 1,
	}

	local function near(expected, actual)
		return actual ~= nil and math.abs(expected - actual) < 0.001
	end

	-- How many of the stat set's own mods say the skill's cast time is its attack time
	local function overrides(statSet)
		local count = 0
		for _, baseMod in ipairs(statSet.baseMods or { }) do
			if baseMod.name == "SkillData" and baseMod.value.key == "castTimeOverridesAttackTime" then
				count = count + 1
			end
		end
		return count
	end

	local function equip(baseName)
		build.itemsTab:CreateDisplayItemFromRaw("New Item\n" .. baseName)
		build.itemsTab:AddDisplayItem()
	end

	-- Puts the skill's gem in the build as its only group, at the gem's highest level, and calculates. Returns the
	-- output, the skill PoB calculated and its flags.
	local function calculate(skillId)
		local gemId = data.gemForSkill[data.skills[skillId]]
		assert.is_not_nil(gemId, skillId .. " has no gem")
		local gem = data.gems[gemId]
		local group = {
			label = "",
			enabled = true,
			gemList = { {
				gemId = gemId,
				nameSpec = gem.name,
				level = gem.naturalMaxLevel,
				quality = 0,
				count = 1,
				enabled = true,
				enableGlobal1 = true,
				enableGlobal2 = true,
			} },
		}
		build.skillsTab.socketGroupList = { group }
		build.skillsTab:SetDisplayGroup(group)
		build.mainSocketGroup = 1
		group.mainActiveSkill = 1
		group.mainActiveSkillCalcs = 1
		build.buildFlag = true
		runCallback("OnFrame")
		local err = launch.promptMsg
		launch.promptMsg = nil
		assert.is_nil(err)
		local mainSkill = build.calcsTab.mainEnv.player.mainSkill
		assert.are.equals(skillId, mainSkill.activeEffect.grantedEffect.id)
		return build.calcsTab.mainOutput, mainSkill, mainSkill.activeEffect.statSet.skillFlags
	end

	local function report(wrong)
		assert.are.equals(0, #wrong, "\n" .. table.concat(wrong, "\n"))
	end

	before_each(function()
		newBuild()
	end)

	it("knows every skill the data gives an attack time", function()
		local expected = { }
		for _, case in ipairs(MAIN_HAND) do
			expected[case.id] = case.attackTime
		end
		for skillId, attackTime in pairs(OFF_HAND) do
			expected[skillId] = attackTime
		end
		for skillId, attackTime in pairs(expected) do
			assert.is_not_nil(data.skills[skillId], skillId .. " is not in data.skills")
			local levels = 0
			for index, level in pairs(data.skills[skillId].levels) do
				levels = levels + 1
				-- The same at every level: a skill has one cast time, which is where the fix puts the attack time
				assert.are.equals(attackTime, level.attackTime, skillId .. " level " .. index)
			end
			assert.is_true(levels > 0, skillId .. " has no levels")
		end
		-- Caltrops has it at one level only
		for skillId, attackTime in pairs(TRIGGERED) do
			assert.is_not_nil(data.skills[skillId], skillId .. " is not in data.skills")
			assert.are.equals(attackTime, data.skills[skillId].levels[1].attackTime, skillId)
			expected[skillId] = attackTime
		end
		-- A skill a new export gives an attackTime belongs in one of the lists above, by the hand it attacks with,
		-- once its gem's Attack Time is checked
		for skillId, grantedEffect in pairs(data.skills) do
			for _, level in pairs(grantedEffect.levels or { }) do
				if level.attackTime then
					assert.is_not_nil(expected[skillId], skillId .. " has an attackTime and is in none of this spec's lists")
					break
				end
			end
		end
	end)

	it("gives the main-hand skills their attack time on every stat set, and leaves the others alone", function()
		local wrong = { }
		for _, case in ipairs(MAIN_HAND) do
			local grantedEffect = data.skills[case.id]
			if grantedEffect.castTime ~= case.attackTime / 1000 then
				table.insert(wrong, ("%s: cast time %s, not %s"):format(case.id, tostring(grantedEffect.castTime), case.attackTime / 1000))
			end
			assert.is_true(#grantedEffect.statSets > 0, case.id)
			for index, statSet in ipairs(grantedEffect.statSets) do
				if overrides(statSet) ~= 1 then
					table.insert(wrong, ("%s stat set %d: castTimeOverridesAttackTime %d times"):format(case.id, index, overrides(statSet)))
				end
			end
		end
		for _, list in ipairs({ OFF_HAND, TRIGGERED }) do
			for skillId in pairs(list) do
				for index, statSet in ipairs(data.skills[skillId].statSets) do
					if overrides(statSet) ~= 0 then
						table.insert(wrong, ("%s stat set %d: castTimeOverridesAttackTime, and it attacks with the off hand"):format(skillId, index))
					end
				end
			end
		end
		report(wrong)
	end)

	it("attacks at the skill's own time with the main hand, whatever the weapon's speed", function()
		local wrong = { }
		for _, case in ipairs(MAIN_HAND) do
			newBuild()
			equip(case.weapon)
			local output, mainSkill, flags = calculate(case.id)
			assert.is_true(flags.weapon1Attack, case.id .. " doesn't attack with the main hand")
			-- The weapon's own speed is another one, so this tells the two apart
			local ownRate = 1000 / case.attackTime
			local weaponRate = build.calcsTab.mainEnv.player.weaponData1.AttackRate
			assert.is_true(math.abs(weaponRate - ownRate) > 0.01, case.id .. ": " .. case.weapon .. " attacks at the skill's own rate")
			assert.are.equals(case.cooldown or false, output.Cooldown ~= nil, case.id .. " cooldown")
			local expected = case.cooldown and 1 / output.Cooldown or ownRate
			if not near(expected, output.Speed) or not mainSkill.skillData.castTimeOverridesAttackTime then
				table.insert(wrong, ("%s, Attack Time %.2f sec, with a %s (%.2f attacks per second): PoB gives %s uses per second, not %.3f%s"):format(
					case.name, case.attackTime / 1000, case.weapon, weaponRate, tostring(output.Speed), expected,
					mainSkill.skillData.castTimeOverridesAttackTime and "" or "; the skill's own time isn't used"))
			end
		end
		report(wrong)
	end)

	it("applies attack speed modifiers to the skill's own time", function()
		-- Worldcutter, "Attack Time: 2.67 sec" (2.666 in the data), with 10% increased Attack Speed
		equip("Corroded Longsword")
		build.configTab.input.customMods = "10% increased Attack Speed"
		build.configTab:BuildModList()
		local output = calculate("WorldcutterPlayer")
		assert.is_true(near(1.1 / 2.666, output.Speed), ("Worldcutter: %s uses per second, not %.3f"):format(tostring(output.Speed), 1.1 / 2.666))
	end)

	it("still attacks at the skill's own time with the shield", function()
		-- Raise Shield "Attack Time: 0.55 sec", Shield Charge 0.60, Resonating Shield 0.80, in PoB's off-hand pass,
		-- with a one-handed sword in the main hand
		local wrong = { }
		for _, skillId in ipairs({ "ShieldBlockPlayer", "ShieldChargePlayer", "ResonatingShieldPlayer" }) do
			newBuild()
			equip("Shortsword")
			equip("Splintered Tower Shield")
			local output, mainSkill, flags = calculate(skillId)
			assert.is_true(flags.weapon2Attack, skillId .. " doesn't attack with the shield")
			assert.is_falsy(flags.weapon1Attack, skillId .. " attacks with the main hand")
			assert.is_falsy(mainSkill.skillData.castTimeOverridesAttackTime, skillId)
			if not near(1000 / OFF_HAND[skillId], output.Speed) then
				table.insert(wrong, ("%s: PoB gives %s uses per second, not %.3f"):format(skillId, tostring(output.Speed), 1000 / OFF_HAND[skillId]))
			end
		end
		report(wrong)
	end)
end)
