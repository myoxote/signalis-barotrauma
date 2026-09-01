Networking.Receive("Replika_AddToCrew", function(message)
	local id = message.ReadUInt16()
	local attempts = 0
	local maxAttempts = 10
	local retryDelay = 250 

	local function tryAdd()
		local character = Entity.FindEntityByID(id)

		if character ~= nil then
			if Game.IsMultiplayer and Character.Controlled then
				if character.TeamID ~= Character.Controlled.TeamID then return end
			end
			Game.GameSession.CrewManager.AddCharacter(character)
		else
			attempts = attempts + 1
			if attempts > maxAttempts then
				print("Replika: gave up finding character " .. id .. " to add to local crew list")
				return
			end
			Timer.Wait(tryAdd, retryDelay)
		end
	end

	tryAdd()
end)