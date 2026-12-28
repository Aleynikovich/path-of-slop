-- Path of Slop #62: what 1.0 changed in Mace, Spear and Quarterstaff skills that PoB's data has but PoB doesn't
-- calculate (src/Ext/Fixes/Melee1_0.lua). Each skill is alone in the build, with the plain lowest-level weapon of its
-- type, against an enemy with no armour or evasion.
describe("TestSlopFix62", function()
	local function setup(gem, weapon, config)
		newBuild()
		build.configTab.input.enemyIsBoss = "None"
		build.configTab.input.enemyArmour = 0
		build.configTab.input.enemyEvasion = 0
		build.configTab.input.enemyLevel = 1
		for var, value in pairs(config or { }) do
			build.configTab.input[var] = value
		end
		build.configTab:BuildModList()
		build.itemsTab:CreateDisplayItemFromRaw("New Item\n" .. weapon)
		build.itemsTab:AddDisplayItem()
		build.skillsTab:PasteSocketGroup(gem)
		build.mainSocketGroup = 1
		runCallback("OnFrame")
	end

	local function mainSkill()
		return build.calcsTab.mainEnv.player.mainSkill
	end

	local function useStatSet(index)
		local activeEffect = mainSkill().activeEffect
		activeEffect.srcInstance.statSet = { [activeEffect.grantedEffect.id] = index }
		build.buildFlag = true
		runCallback("OnFrame")
	end

	local function averageHit()
		return build.calcsTab.mainOutput.MainHand.AverageHit
	end

	it("gives Rake up to 100% more damage by distance, and up to 140% at 20% quality", function()
		-- "Deals up to 100% more Damage, based on the distance travelled"; 1.0.0 patch notes: "Quality now grants Deals up
		-- to an additional 40% more damage, based on the distance travelled (previously 30%)"
		for quality, expected in pairs({ [0] = 2, [20] = 2.4 }) do
			setup("Rake 20/" .. quality .. "  1", "Hardwood Spear", { enemyDistance = 0 })
			local close = averageHit()
			setup("Rake 20/" .. quality .. "  1", "Hardwood Spear", { enemyDistance = 50 })
			assert.are.near(expected, averageHit() / close, 0.05)
		end
	end)

	it("gives Tasalio's Charge up to 100% more damage by distance", function()
		setup("Tasalio's Charge 20/0  1", "Hardwood Spear", { enemyDistance = 0 })
		local close = averageHit()
		setup("Tasalio's Charge 20/0  1", "Hardwood Spear", { enemyDistance = 50 })
		assert.are.near(2, averageHit() / close, 0.05)
	end)

	it("gives Glacial Cascade's final burst 345% more damage against a Frozen enemy at level 20", function()
		-- 1.0.0 patch notes: "More damage from Final Burst consuming enemies' Freeze ... 250-345% at levels 1-20"
		setup("Glacial Cascade 20/0  1", "Wrapped Quarterstaff")
		useStatSet(2)
		local notFrozen = averageHit()
		setup("Glacial Cascade 20/0  1", "Wrapped Quarterstaff", { conditionEnemyFrozen = true })
		useStatSet(2)
		assert.are.near(4.45, averageHit() / notFrozen, 0.05)
	end)

	it("gives Flicker Strike's extra strikes 185% more attack speed", function()
		-- 1.0.0 patch notes: "Fixed a bug where Flicker Strike described its additional strikes as having 285% more attack
		-- speed, when they actually had 185%". 2 extra strikes for each Power Charge consumed.
		setup("Flicker Strike 20/0  1", "Wrapped Quarterstaff")
		local oneStrike = build.calcsTab.mainOutput.Speed
		setup("Flicker Strike 20/0  1", "Wrapped Quarterstaff", { usePowerCharges = true, overridePowerCharges = 3 })
		local extra = mainSkill().skillData.averageBurstHits - 1
		assert.are.equals(6, extra)
		assert.are.near((1 + extra) / (1 + extra / 2.85), build.calcsTab.mainOutput.Speed / oneStrike, 0.01)
	end)

	it("gives Supercharged Slam a stage more at 20% quality", function()
		setup("Supercharged Slam 20/0  1", "Felled Greatclub")
		local stages = mainSkill().skillModList:Sum("BASE", mainSkill().skillCfg, "Multiplier:SuperchargedSlamMaxStages")
		setup("Supercharged Slam 20/20  1", "Felled Greatclub")
		assert.are.equals(stages + 1, mainSkill().skillModList:Sum("BASE", mainSkill().skillCfg, "Multiplier:SuperchargedSlamMaxStages"))
	end)

	it("lets Molten Blast Break Armour", function()
		setup("Molten Blast 20/0  1", "Felled Greatclub")
		assert.is_true(build.calcsTab.mainEnv.player.modDB:Flag(nil, "Condition:CanArmourBreak"))
	end)

	it("counts Whirlwind Lance's whirlwind as projectile damage, not melee", function()
		local function withMod(line)
			setup("Whirlwind Lance 20/0  1", "Hardwood Spear", { customMods = line })
			useStatSet(2)
			return averageHit()
		end
		local plain = withMod("")
		assert.are.near(2, withMod("100% increased Projectile Damage") / plain, 0.05)
		assert.are.near(1, withMod("100% increased Melee Damage") / plain, 0.001)
	end)
end)
