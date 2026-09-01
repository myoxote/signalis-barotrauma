local characterIDs = {"Starling", "Storch"}
local jobIDs = {"Starling", "Storch"}

local function MoveInvSlot(oldCharacter, newCharacter, invSlot)
	local item = oldCharacter.Inventory.GetItemInLimbSlot(invSlot)
	if item == nil then return end
	item.Drop()
	local index = newCharacter.Inventory.FindLimbSlot(invSlot)
	newCharacter.Inventory.TryPutItem(item, index, true, false, newCharacter, true, false)
end

local function TransferAllItems(oldCharacter, newCharacter)
	if not oldCharacter.Inventory then return end

	local slots = {
		InvSlotType.Card, InvSlotType.Headset, InvSlotType.Head,
		InvSlotType.OuterClothes, InvSlotType.InnerClothes,
		InvSlotType.LeftHand, InvSlotType.RightHand, InvSlotType.Bag
	}
	for _, slot in pairs(slots) do
		MoveInvSlot(oldCharacter, newCharacter, slot)
	end

	for _, item in pairs(oldCharacter.Inventory.FindAllItems()) do
		item.Drop()
		newCharacter.TryPutItemInAnySlot(item)
	end
end

local function TransferTalents(oldCharacter, newCharacter)
	for _, talent in pairs(oldCharacter.CharacterTalents) do
		newCharacter.GiveTalent(talent.Prefab, true)
	end
end

local function TransferSkills(oldCharacter, newCharacter)
	for skillIdentifier, _ in pairs(StatTypes) do
		local level = oldCharacter.GetSkillLevel(skillIdentifier)
		if level and level > 0 then
			newCharacter.Info.SetSkillLevel(skillIdentifier, level, false)
		end
	end
end

local function TransferHealth(oldCharacter, newCharacter)
	local node = XElement("root")
	oldCharacter.CharacterHealth.Save(node)
	newCharacter.CharacterHealth.Load(node)
end

local function BuildNewInfo(speciesName, oldCharacter, client)
	local source = oldCharacter.Info
	local nameForInfo = client and client.Name or oldCharacter.Name

	local info = CharacterInfo(speciesName, nameForInfo, nameForInfo, source.Job)
	info.Salary = source.Salary
	info.SetExperience(source.ExperiencePoints)
	info.PermanentlyDead = source.PermanentlyDead
	info.RenamingEnabled = source.RenamingEnabled

	if client and client.CharacterInfo then
		info.Head = client.CharacterInfo.Head
	elseif source then
		info.Head = source.Head
	end
	info.Head.HairIndex = 1
	info.Head.BeardIndex = 0
	info.Head.MoustacheIndex = 0
	info.Head.FaceAttachmentIndex = 0

	return info
end

local function AddToCrew(character)
	Game.GameSession.CrewManager.AddCharacter(character)

	local netMsg = Networking.Start("Replika_AddToCrew")
	netMsg.WriteUInt16(character.ID)
	Networking.Send(netMsg, nil, DeliveryMethod.Reliable)
end

local function RespawnCharacter(character, jobID, speciesName)
	print("Respawning " .. character.Name .. " as " .. speciesName)

	Entity.Spawner.AddCharacterToSpawnQueue(speciesName, character.WorldPosition, function(newCharacter)
		local client = nil
		for _, value in pairs(Client.ClientList) do
			if value.Character == character then
				client = value
			end
		end

		newCharacter.TeamID = character.TeamID
		newCharacter.Info = BuildNewInfo(speciesName, character, client)
		newCharacter.TeamID = character.TeamID

		if client ~= nil then
			client.SetClientCharacter(newCharacter)
		end

		AddToCrew(newCharacter)

		local ok, err = pcall(TransferAllItems, character, newCharacter)
		if not ok then print("Replika respawn: item transfer failed: " .. tostring(err)) end

		ok, err = pcall(TransferTalents, character, newCharacter)
		if not ok then print("Replika respawn: talent transfer failed: " .. tostring(err)) end

		ok, err = pcall(TransferSkills, character, newCharacter)
		if not ok then print("Replika respawn: skill transfer failed: " .. tostring(err)) end

		ok, err = pcall(TransferHealth, character, newCharacter)
		if not ok then print("Replika respawn: health transfer failed: " .. tostring(err)) end

		if CLIENT then
			character.Remove()
		else
			Entity.Spawner.AddEntityToRemoveQueue(character)
		end
	end)
end

Hook.Add("character.created", "convertJobsReplika", function(character)
	Timer.Wait(function()
		if character == nil or character.Removed then return end

		for key, jobID in pairs(jobIDs) do
			if character.HasJob(jobID) and character.IsHuman and character.SpeciesName == "Human" then
				RespawnCharacter(character, jobID, characterIDs[key])
			elseif not character.IsHuman and character.Name == characterIDs[key] then
				print("deleted duplicate character ", character.Name)

				if character.Inventory then
					for _, items in pairs(character.Inventory.FindAllItems()) do
						Entity.Spawner.AddItemToRemoveQueue(items)
					end
				end
				Entity.Spawner.AddEntityToRemoveQueue(character)
			end
		end
	end, 500)
end)

Hook.Add("character.death", "transferItemsReplika", function(character)
	if not character.Inventory then return end

	local isOurSpecies = false
	for _, speciesName in pairs(characterIDs) do
		if character.SpeciesName == speciesName then
			isOurSpecies = true
			break
		end
	end
	if not isOurSpecies then return end

	Entity.Spawner.AddItemToSpawnQueue(ItemPrefab.Prefabs["duffelbag"], character.WorldPosition, nil, nil, function(item)
		for _, transferItem in pairs(character.Inventory.FindAllItems()) do
			item.OwnInventory.TryPutItem(transferItem, nil, {InvSlotType.Any})
		end
	end)
end)
