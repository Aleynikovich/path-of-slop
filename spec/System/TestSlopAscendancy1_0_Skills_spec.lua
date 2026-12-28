-- Path of Slop #84: the six skills the Master at Arms' two choice passives grant. Upstream's 1.0 data (PoB 0.26.0)
-- has the skills, and PoB's own "Grants Skill:" pattern finds them by name, so there is no fix behind this spec. It
-- keeps that true: allocating each option must put its skill in the skill list, and the skill must calculate and show
-- its tooltip without an error.
describe("TestSlopAscendancy1_0 Master at Arms' granted skills", function()
	local gemTooltip = LoadModule("Classes/GemTooltip")
	local GEMS = "Metadata/Items/Gems/"

	-- The choice passive, its option and the skill the option grants. The ids are the ones the game's own tables give
	-- the skill (read from an install of Steam build 27643583): the option's PassiveSkills row names a SkillGems row
	-- in its GrantedSkill column, and that gem's GemEffects row (the gem here) names the GrantedEffects rows (the
	-- skill, and the gem's other skills in the game's order).
	local GRANTED = {
		{
			passive = "Lessons in War", option = "Redblade", skill = "Forge of the Molten One",
			skillId = "RedbladeForgePlayer", gemId = GEMS .. "SkillGemRedbladeForge",
			others = { "RedbladeForgeFlarePlayer", "RedbladeForgeEruptionPlayer" },
		},
		{
			passive = "Lessons in War", option = "Mutewind", skill = "Tempest of the Snowy Peaks",
			skillId = "MutewindTempestPlayer", gemId = GEMS .. "SkillGemMutewindTempest",
			others = { "MutewindTempestSnowballPlayer" },
		},
		{
			passive = "Lessons in War", option = "Brinerot", skill = "Conduit of the Stormy Seas",
			skillId = "BrinerotConduitPlayer", gemId = GEMS .. "SkillGemBrinerotConduit",
			others = { "BrinerotLivingLightningPlayer", "BrinerotLivingLightningZapPlayer", "BrinerotArcingLightningPlayer" },
		},
		{
			passive = "Formative Years", option = "Blackguard Training", skill = "Blades of the Blackguard",
			skillId = "WeaponmasterTriggeredBladePillarPlayer", gemId = GEMS .. "SkillGemWeaponmasterTriggeredBladePillar",
			others = { },
		},
		{
			passive = "Formative Years", option = "Pit Fighter", skill = "Blood of the Arena",
			skillId = "WeaponmasterBloodLossReservationPlayer", gemId = GEMS .. "SkillGemWeaponmasterBloodLossReservation",
			others = { },
		},
		{
			passive = "Formative Years", option = "Slumborn Cunning", skill = "Sand of the Dunes",
			skillId = "SandDiskPlayer", gemId = GEMS .. "SkillGemWeaponmasterEncrust",
			others = { },
		},
	}

	-- Calculates the build as a frame of PoB's window does, and fails with the error PoB caught, if any
	local function calculate(what)
		build.buildFlag = true
		runCallback("OnFrame")
		local err = launch.promptMsg
		launch.promptMsg = nil
		assert.is_nil(err, what .. ": " .. tostring(err))
		return build.calcsTab.mainEnv
	end

	local function selectMasterAtArms()
		build.spec:SelectClass(build.spec.tree.classNameMap["Duelist"])
		for ascendClassId, ascendClass in pairs(build.spec.curClass.classes) do
			if ascendClass.name == "Master at Arms" then
				build.spec:SelectAscendClass(ascendClassId)
			end
		end
		assert.are.equals("Master at Arms", build.spec.curAscendClassName)
	end

	-- The Master at Arms' choice passive with this name, as the tree file has it
	local function choicePassive(name)
		for id, node in pairs(build.spec.tree.nodes) do
			if node.ascendancyName == "Master at Arms" and node.isMultipleChoiceVariant and node.name == name then
				return id, node
			end
		end
		error(name .. " isn't on the tree")
	end

	-- Picks an option of a choice passive, as choosing it in the tree does
	local function choose(passive, optionName)
		local id, treeNode = choicePassive(passive)
		for _, option in ipairs(treeNode.options) do
			if option.name == optionName then
				assert.is_true(build.spec:SwitchVariantNode(id, option.effectId))
				assert.are.equals(optionName, build.spec.nodes[id].dn)
				build.spec:AddUndoState()
				return id
			end
		end
		error(passive .. " has no option " .. optionName)
	end

	-- Allocates a choice passive and the path to it, with this option. Returns the passive's node id.
	local function allocate(passive, optionName)
		local id = choicePassive(passive)
		build.spec:AllocNode(build.spec.nodes[id])
		assert.is_true(build.spec.nodes[id].alloc, passive .. " didn't allocate")
		return choose(passive, optionName)
	end

	-- The skill group PoB makes for the skill a passive grants, and its place in the skill list
	local function grantedGroup(nodeId)
		for index, group in ipairs(build.skillsTab.socketGroupList) do
			if group.source == "Tree:" .. nodeId then
				return group, index
			end
		end
	end

	local function isActive(env, skillId)
		for _, activeSkill in ipairs(env.player.activeSkillList) do
			if activeSkill.activeEffect.grantedEffect.id == skillId then
				return true
			end
		end
		return false
	end

	-- The lowest level weapon base of a type the skill can be used with, by name; nil for a skill that needs none
	local function weaponFor(grantedEffect)
		local best
		for _, base in pairs(data.itemBases) do
			if base.weapon and not base.hidden and grantedEffect.weaponTypes and grantedEffect.weaponTypes[base.type] then
				local level, bestLevel = base.req.level or 1, best and (best.req.level or 1)
				if not best or level < bestLevel or (level == bestLevel and base.id < best.id) then
					best = base
				end
			end
		end
		return best and best.name
	end

	before_each(function()
		newBuild()
		runCallback("OnFrame")
		launch.promptMsg = nil
	end)

	it("has each skill, its gem and the gem's other skills", function()
		for _, granted in ipairs(GRANTED) do
			local grantedEffect = data.skills[granted.skillId]
			assert.is_not_nil(grantedEffect, granted.skill .. " has no skill " .. granted.skillId)
			assert.are.equals(granted.skill, grantedEffect.name)
			local gem = data.gems[granted.gemId]
			assert.is_not_nil(gem, granted.skill .. " has no gem " .. granted.gemId)
			assert.are.equals(granted.skill, gem.name)
			assert.are.equals(grantedEffect, gem.grantedEffect)
			assert.are.equals(granted.gemId, data.gemForSkill[grantedEffect])
			assert.are.equals(granted.gemId, data.gemForBaseName[granted.skill:lower()])
			assert.are.equals(#granted.others, #gem.additionalGrantedEffects, granted.skill)
			for index, skillId in ipairs(granted.others) do
				assert.is_not_nil(data.skills[skillId], granted.skill .. " has no skill " .. skillId)
				assert.are.equals(data.skills[skillId], gem.additionalGrantedEffects[index])
			end
		end
	end)

	it("reads each option's line as granting the skill", function()
		for _, granted in ipairs(GRANTED) do
			local line = "Grants Skill: " .. granted.skill
			-- Data/ModCache.lua is generated, and can hold an older result for the line: this checks the parser
			modLib.parseModCache[line] = nil
			local list, extra = modLib.parseMod(line)
			assert.is_nil(extra, line .. " has text PoB doesn't read: " .. tostring(extra))
			assert.is_not_nil(list, line .. " isn't read at all")
			assert.are.equals(1, #list, line)
			assert.are.equals("ExtraSkill", list[1].name)
			assert.are.equals(granted.skillId, list[1].value.skillId)
		end
	end)

	it("has the options and their lines on the tree", function()
		for _, granted in ipairs(GRANTED) do
			local _, treeNode = choicePassive(granted.passive)
			local found
			for _, option in ipairs(treeNode.options) do
				if option.name == granted.option then
					found = option
				end
			end
			assert.is_not_nil(found, granted.passive .. " has no option " .. granted.option)
			assert.are.same({ "Grants Skill: " .. granted.skill }, found.stats)
		end
	end)

	for _, granted in ipairs(GRANTED) do
		it("grants " .. granted.skill .. " when " .. granted.passive .. " is allocated with " .. granted.option, function()
			selectMasterAtArms()
			local weapon = weaponFor(data.skills[granted.skillId])
			if weapon then
				build.itemsTab:CreateDisplayItemFromRaw("New Item\n" .. weapon)
				build.itemsTab:AddDisplayItem()
			end
			local env = calculate("before " .. granted.passive)
			assert.is_false(isActive(env, granted.skillId))

			local nodeId = allocate(granted.passive, granted.option)
			env = calculate(granted.option)
			-- The skill is in the skill list, as a group of the passive's own
			local group, index = grantedGroup(nodeId)
			assert.is_not_nil(group, granted.option .. " made no skill group")
			assert.are.equals(1, #group.gemList)
			local gemInstance = group.gemList[1]
			assert.are.equals(granted.skillId, gemInstance.skillId)
			assert.is_true(gemInstance.fromTree)
			assert.is_true(gemInstance.enabled)
			-- PoB finds the skill's gem from its id
			assert.are.equals(data.gems[granted.gemId], gemInstance.gemData)
			assert.are.equals(granted.skill, gemInstance.nameSpec)
			-- and the character has it
			assert.is_true(isActive(env, granted.skillId), granted.skill .. " isn't among the active skills")

			-- As the main skill it calculates, with each of the gem's skills and each of their stat sets
			build.mainSocketGroup = index
			group.mainActiveSkill = 1
			group.mainActiveSkillCalcs = 1
			env = calculate(granted.skill .. " as the main skill")
			assert.are.equals(granted.skillId, env.player.mainSkill.activeEffect.grantedEffect.id)
			assert.are.equals(1 + #granted.others, #group.displaySkillList)
			for skillIndex, activeSkill in ipairs(group.displaySkillList) do
				local grantedEffect = activeSkill.activeEffect.grantedEffect
				assert.are.equals(skillIndex == 1 and granted.skillId or granted.others[skillIndex - 1], grantedEffect.id)
				for statSet = 1, #grantedEffect.statSets do
					group.mainActiveSkill = skillIndex
					group.mainActiveSkillCalcs = skillIndex
					gemInstance.statSet = { [grantedEffect.id] = statSet }
					gemInstance.statSetCalcs = { [grantedEffect.id] = statSet }
					calculate(granted.skill .. ", skill " .. skillIndex .. " (" .. grantedEffect.id .. "), stat set " .. statSet)
				end
			end
		end)
	end

	it("gives the skill of the option chosen, and takes the other option's away", function()
		selectMasterAtArms()
		local nodeId = allocate("Lessons in War", "Redblade")
		local env = calculate("Redblade")
		assert.is_true(isActive(env, "RedbladeForgePlayer"))

		choose("Lessons in War", "Mutewind")
		env = calculate("Mutewind")
		assert.is_false(isActive(env, "RedbladeForgePlayer"))
		assert.is_true(isActive(env, "MutewindTempestPlayer"))
		assert.are.equals("MutewindTempestPlayer", grantedGroup(nodeId).gemList[1].skillId)

		-- Both choice passives at once: one skill from each
		allocate("Formative Years", "Pit Fighter")
		env = calculate("Mutewind and Pit Fighter")
		assert.is_true(isActive(env, "MutewindTempestPlayer"))
		assert.is_true(isActive(env, "WeaponmasterBloodLossReservationPlayer"))

		-- Without the passive, without its skill; the other passive keeps its own
		local formativeYears = choicePassive("Formative Years")
		build.spec:DeallocNode(build.spec.nodes[nodeId])
		build.spec:AddUndoState()
		env = calculate("Lessons in War deallocated")
		assert.is_false(isActive(env, "MutewindTempestPlayer"))
		assert.is_nil(grantedGroup(nodeId))
		assert.is_true(isActive(env, "WeaponmasterBloodLossReservationPlayer"))
		assert.is_not_nil(grantedGroup(formativeYears))
	end)

	it("shows each skill's tooltip", function()
		for _, granted in ipairs(GRANTED) do
			local gemData = data.gems[granted.gemId]
			for _, level in ipairs({ 1, gemData.naturalMaxLevel }) do
				local tooltip = new("Tooltip")
				tooltip:Tooltip()
				gemTooltip.AddGemTooltip(tooltip, build, {
					gemId = granted.gemId,
					gemData = gemData,
					nameSpec = gemData.name,
					level = level,
					quality = 0,
					count = 1,
					enabled = true,
					enableGlobal1 = true,
					enableGlobal2 = true,
				}, { })
				assert.is_true(#tooltip.lines > 0, granted.skill .. " level " .. level .. " has an empty tooltip")
			end
		end
	end)
end)
