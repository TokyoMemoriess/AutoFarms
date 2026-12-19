-- ================================================ DOCUMENTACION ================================================
-- [ Script hecho por tokyomemoriess en Discord. ]
-- [ Juego: Survive the Killer, Roblox ]
-- !! Antes de que ejecutes esto, procura tener "Se el asesino" en falso. !!
-- [ Script: Autofarm Evento [VERSION COMPLETA] ]
-- [ Funciones: Auto Agarrar Regalos, Anti Trampas del Asesino, Auto Escape, Auto Curarse. ]
-- [ Auto curar elfos no se puede usar ahora mismo. Cuando matcha agregue Attachment0 y Attachment1 en su LuaVM. ]

local configuracion = {
    ["ESCAPAR"] = true, -- si quieres escapar en pleno autofarm entonces dejalo activado, se escapara en 00:55 x ahi.
    --["CURARELFOS"] = true, -- si quieres curar elfos despues de agarrar los regalos entonces dejalo activado.
    ["AGARRARGIFTS"] = true, -- obvio ni necesita decirse
    ["REVIVIROTROS"] = true, -- por si quieres revivir a otras personas para ganar un poco mas de dinero.
    ["RETRASODETP"] = 0.275,
    ["DISTANCIACERCANADELKILLER"] = 40, -- Distancia máxima (en studs) a la que puede estar el Killer para considerarlo una amenaza y evitar revivir a otros jugadores.
    ["DISTANCIASEGURADELKILLER"] = 50, -- Distancia que debe alejarse el Killer para que se vuelva a permitir revivir a otros jugadores.
    ["DISTANCIACAMPINGTARGET"] = 50, -- Distancia máxima (en studs) a la que puede estar el Killer del jugador caido para considerarlo camping y no intentar revivirlo.
    ["DISTANCIASEGURATARGET"] = 60, -- Distancia que debe alejarse el Killer del jugador caido para que se vuelva a permitir revivirlo.
}

local player = game:GetService('Players').LocalPlayer
local replicatedStorage = game:GetService('ReplicatedStorage')
local workspace = game:GetService('Workspace')
local runService = game:GetService("RunService")

local farming = false
local grabbingGifts = false
local rescuingElfs = false
local escaping = false
local currentElfHealing = nil
local liberandose = false
local reviving = false
local preparedParts = {}
local preparedRoot = nil
local originalAnchored = nil
local killerNearby = false
local grabbedLoot = {}
local campThreats = {}

local function isPlayerDead()
    return player:GetAttribute("Dead") == true
end

local function getCharacter()
    local character = player.Character
    if not character then return nil, nil end
    local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
    if not humanoidRootPart then return nil, nil end
    return character, humanoidRootPart
end

local function getKillerDistanceTo(position)
    local nearest = math.huge
    for _, target in ipairs(game:GetService("Players"):GetPlayers()) do
        if target ~= player and target.Team and target.Team.Name == "Killer" then
            local character = target.Character
            local killerRoot = character and character:FindFirstChild("HumanoidRootPart")
            if killerRoot then
                local distance = (killerRoot.Position - position).Magnitude
                if distance < nearest then
                    nearest = distance
                end
            end
        end
    end
    return nearest
end

local function isKillerCampingTarget(target, targetRoot)
    if not targetRoot then return true end
    local distance = getKillerDistanceTo(targetRoot.Position)
    if distance == math.huge then
        campThreats[target] = false
        return false
    end
    local wasThreat = campThreats[target] == true
    local threat
    if wasThreat then
        threat = distance <= configuracion["DISTANCIASEGURATARGET"]
    else
        threat = distance <= configuracion["DISTANCIACAMPINGTARGET"]
    end
    campThreats[target] = threat
    return threat
end

local function prepareCharacter()
    local character, root = getCharacter()
    if not character or not root then return end

    local shouldPrepare = not isPlayerDead() and (farming or escaping or reviving or grabbingGifts or rescuingElfs)

    if shouldPrepare then
        for _, part in ipairs(character:GetDescendants()) do
            if part:IsA("BasePart") then
                if preparedParts[part] == nil then
                    preparedParts[part] = part.CanCollide
                end
                part.CanCollide = false
            end
        end
        if preparedRoot ~= root then
            preparedRoot = root
        end
        root.CanCollide = false
    else
        for part, original in pairs(preparedParts) do
            if part.Parent then
                part.CanCollide = original
            end
            preparedParts[part] = nil
        end
        preparedRoot = nil
        originalAnchored = nil
    end
end

runService.Heartbeat:Connect(function()
    prepareCharacter()
end)

local function getCurrentMapnGamemode()
    local map = workspace:GetAttribute("Map")
    local gamemode = workspace:GetAttribute("MapGameMode")
    if map and gamemode then
        return map, gamemode
    end
end

local function escape()
    if not configuracion["ESCAPAR"] then return end
    if escaping then return end
    if not farming then return end
    if isPlayerDead() then return end

    local timer = workspace:GetAttribute("Timer")
    local exitsOpen = workspace:GetAttribute("ExitsOpen")

    if exitsOpen ~= true and (typeof(timer) ~= "number" or timer > 55) then
        return
    end

    local character, humanoidRootPart = getCharacter()
    if not character or not humanoidRootPart then return end

    local map = getCurrentMapnGamemode()
    if not map then return end

    local currentMap = workspace:FindFirstChild(map)
    if not currentMap then return end

    local exits = currentMap:FindFirstChild("Exits")
    if not exits then return end

    local availableExits = {}
    for _, exit in ipairs(exits:GetChildren()) do
        local trigger = exit:FindFirstChild("Trigger")
        if trigger and trigger:IsA("BasePart") then
            table.insert(availableExits, trigger)
        end
    end

    if #availableExits == 0 then return end

    escaping = true
    farming = false

    local targetExit = availableExits[math.random(1, #availableExits)]
    humanoidRootPart.Position = targetExit.Position
end

local function getNearestDownedSurvivor()
    local _, root = getCharacter()
    if not root then return nil end

    local nearest = nil
    local nearestDistance = math.huge

    for _, target in ipairs(game:GetService("Players"):GetPlayers()) do
        if target ~= player
            and target.Team
            and target.Team.Name == "Survivor"
            and target:GetAttribute("Downed") == true then

            local lives = target:GetAttribute("Lives")
            local character = target.Character
            local targetRoot = character and character:FindFirstChild("HumanoidRootPart")

            if targetRoot and typeof(lives) == "number" and lives > 0 then
                if not isKillerCampingTarget(target, targetRoot) then
                    local distance = (targetRoot.Position - root.Position).Magnitude
                    if distance < nearestDistance then
                        nearestDistance = distance
                        nearest = target
                    end
                end
            end
        end
    end

    return nearest
end

local function isKillerNearby()
    if isPlayerDead() then return true end
    local _, root = getCharacter()
    if not root then return true end

    local nearestDistance = math.huge
    local killerFound = false

    for _, target in ipairs(game:GetService("Players"):GetPlayers()) do
        if target ~= player and target.Team and target.Team.Name == "Killer" then
            killerFound = true
            local character = target.Character
            local killerRoot = character and character:FindFirstChild("HumanoidRootPart")
            if killerRoot then
                local distance = (killerRoot.Position - root.Position).Magnitude
                nearestDistance = math.min(nearestDistance, distance)
            end
        end
    end

    if not killerFound then
        killerNearby = false
        return false
    end

    if killerNearby then
        killerNearby = nearestDistance <= configuracion["DISTANCIASEGURADELKILLER"]
    else
        killerNearby = nearestDistance <= configuracion["DISTANCIACERCANADELKILLER"]
    end

    return killerNearby
end

local function grabLoot()
    if isPlayerDead() then return end
    if not configuracion["AGARRARGIFTS"] then return end
    if not farming then return end

    local character, humanoidRootPart = getCharacter()
    local map, gamemode = getCurrentMapnGamemode()

    if not character or not humanoidRootPart then return end
    if not map or not gamemode then return end

    local m = workspace:FindFirstChild(map)
    if not m then return end

    local lootSpawned = m:FindFirstChild("LootSpawns")
    if not lootSpawned then return end

    local now = os.clock()
    for loot, info in pairs(grabbedLoot) do
        if not loot.Parent then
            grabbedLoot[loot] = nil
        else
            local disabled = loot:GetAttribute("Disabled")
            if disabled == true then
                info.wasDisabled = true
            elseif info.wasDisabled and disabled == false then
                grabbedLoot[loot] = nil
            elseif not info.wasDisabled and (now - info.time) > 3 then
                grabbedLoot[loot] = nil
            end
        end
    end

    for _, loot in ipairs(lootSpawned:GetChildren()) do
        if not farming then break end
        if isPlayerDead() then break end
        if configuracion["REVIVIROTROS"] and getNearestDownedSurvivor() and not isKillerNearby() then return end

        if loot.Parent and grabbedLoot[loot] == nil and loot:GetAttribute("Disabled") == false then
            character, humanoidRootPart = getCharacter()
            if not character or not humanoidRootPart then break end
            if player:GetAttribute("Downed") == true then break end
            if isPlayerDead() then break end

            humanoidRootPart.Position = loot.Position
            grabbedLoot[loot] = { wasDisabled = false, time = os.clock() }
            task.wait(configuracion["RETRASODETP"])
        end
    end
end

local function getFarthestSurvivorFromKiller()
    local killer = nil
    for _, target in ipairs(game:GetService("Players"):GetPlayers()) do
        if target.Team and target.Team.Name == "Killer" then
            killer = target
            break
        end
    end

    if not killer then return nil end

    local killerCharacter = killer.Character
    local killerRoot = killerCharacter and killerCharacter:FindFirstChild("HumanoidRootPart")
    if not killerRoot then return nil end

    local farthestPlayer = nil
    local farthestDistance = -math.huge

    for _, target in ipairs(game:GetService("Players"):GetPlayers()) do
        if target ~= player and target.Team and target.Team.Name == "Survivor" and target:GetAttribute("Downed") == false then
            local character = target.Character
            local root = character and character:FindFirstChild("HumanoidRootPart")
            if root then
                local distance = (root.Position - killerRoot.Position).Magnitude
                if distance > farthestDistance then
                    farthestDistance = distance
                    farthestPlayer = target
                end
            end
        end
    end

    return farthestPlayer
end

local function revivePlayer()
    if not configuracion["REVIVIROTROS"] then return true end
    if reviving then return false end
    if isPlayerDead() then return false end

    reviving = true

    while farming and not isPlayerDead() do
        if player:GetAttribute("Downed") == true then break end

        local target = getNearestDownedSurvivor()
        if not target then break end
        if isKillerNearby() then break end

        while farming
            and not isPlayerDead()
            and target.Parent
            and target:GetAttribute("Downed") == true
            and player:GetAttribute("Downed") ~= true
            and not isKillerNearby() do

            local lives = target:GetAttribute("Lives")
            if typeof(lives) ~= "number" or lives <= 0 then break end

            local targetCharacter = target.Character
            local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
            if not targetRoot then break end
            if isKillerCampingTarget(target, targetRoot) then break end

            local _, root = getCharacter()

            if root then
                prepareCharacter()
                root.CFrame = targetRoot.CFrame * CFrame.new(0, 5, 0)
            end

            task.wait(0.05)
        end

        task.wait(0.05)
    end

    reviving = false
    return true
end

local function autoHeal()
    if isPlayerDead() then return false end
    if player:GetAttribute("Downed") ~= true then return true end
    if rescuingElfs then return false end

    rescuingElfs = true

    while player:GetAttribute("Downed") == true and not isPlayerDead() do
        local lives = player:GetAttribute("Lives")
        if typeof(lives) == "number" and lives <= 0 then
            rescuingElfs = false
            return false
        end

        local target = getFarthestSurvivorFromKiller()
        if target then
            local targetCharacter = target.Character
            local targetRoot = targetCharacter and targetCharacter:FindFirstChild("HumanoidRootPart")
            local character, root = getCharacter()
            if targetRoot and root then
                root.Position = targetRoot.Position
            end
        end

        task.wait(0.1)
    end

    rescuingElfs = false
    return true
end

local function startFarmingLoop()
    if farming then return end
    farming = true

    task.spawn(function()
        while farming do
            if isPlayerDead() then
                farming = false
                escaping = false
                break
            end

            if player:GetAttribute("Downed") == true then
                local healed = autoHeal()
                if not healed then
                    farming = false
                    break
                end
                task.wait(0.05)
                continue
            end

            local character, root = getCharacter()
            local humanoid = character and character:FindFirstChildOfClass("Humanoid")

            if not character or not root or not humanoid or humanoid.Health <= 0 or isPlayerDead() then
                farming = false
                escaping = false
                break
            end

            if configuracion["REVIVIROTROS"] then
                local downedSurvivor = getNearestDownedSurvivor()
                if downedSurvivor and not isKillerNearby() then
                    revivePlayer()
                    if player:GetAttribute("Downed") == true then
                        continue
                    end
                    if isPlayerDead() then
                        farming = false
                        escaping = false
                        break
                    end
                    task.wait(0.05)
                    continue
                end
            end

            local map, gamemode = getCurrentMapnGamemode()
            if not map or not gamemode then
                task.wait(0.2)
                continue
            end

            escape()
            if not farming then break end

            grabLoot()

            task.wait(0.05)
        end
    end)
end

local function liberateTrap()
    if liberandose then return end
    if isPlayerDead() then return end
    liberandose = true

    while player:GetAttribute("IsTrapped") == true and not isPlayerDead() do
        keypress(0x20)
        task.wait()
        keyrelease(0x20)
        task.wait()
    end

    keyrelease(0x20)
    liberandose = false
end

startFarmingLoop()

task.spawn(function()
    while true do
        if player:GetAttribute("IsTrapped") == true and not isPlayerDead() and not liberandose then
            task.spawn(liberateTrap)
        end
        task.wait(0.1)
    end
end)

task.spawn(function()
    local wasDead = isPlayerDead()
    while true do
        task.wait(0.2)
        local nowDead = isPlayerDead()
        if wasDead and not nowDead then
            escaping = false
            if not farming then
                startFarmingLoop()
            end
        end
        wasDead = nowDead
    end
end)