-- ============================================================
--  SCP FOUNDATION GAME LOGIC
--  Place this Script in ServerScriptService
--  Works alongside the generated facility from FacilityGenerator.lua
-- ============================================================

local Players       = game:GetService("Players")
local Teams         = game:GetService("Teams")
local Workspace     = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- ── Team setup ───────────────────────────────────────────────
local function setupTeams()
    -- Remove any existing default teams
    for _, t in ipairs(Teams:GetTeams()) do t:Destroy() end

    local teamDefs = {
        { name = "D-Class",           color = BrickColor.new("Bright orange"),  autoAssign = true },
        { name = "Scientist",         color = BrickColor.new("Bright yellow"),  autoAssign = false },
        { name = "MTF (Nine-Tailed Fox)", color = BrickColor.new("Bright blue"), autoAssign = false },
        { name = "Chaos Insurgency",  color = BrickColor.new("Reddish brown"),  autoAssign = false },
        { name = "SCP",               color = BrickColor.new("Really red"),     autoAssign = false },
        { name = "Spectator",         color = BrickColor.new("Dark grey"),      autoAssign = false },
    }

    for _, def in ipairs(teamDefs) do
        local team = Instance.new("Team")
        team.Name        = def.name
        team.TeamColor   = def.color
        team.AutoAssignable = def.autoAssign
        team.Parent      = Teams
    end
end

-- ── Player join: assign starter loadout tag ──────────────────
local function onPlayerAdded(player)
    player.CharacterAdded:Connect(function(char)
        -- Give basic character stats via leaderstats
        local ls = Instance.new("Folder")
        ls.Name   = "leaderstats"
        ls.Parent = player

        local teamStat = Instance.new("StringValue")
        teamStat.Name   = "Role"
        teamStat.Value  = player.Team and player.Team.Name or "None"
        teamStat.Parent = ls

        local health = Instance.new("NumberValue")
        health.Name   = "HP"
        health.Value  = 100
        health.Parent = ls

        -- Set character health max
        local hum = char:WaitForChild("Humanoid")
        hum.MaxHealth = 100
        hum.Health    = 100

        -- Team-specific walk speed
        local speed = 16
        if player.Team then
            local tn = player.Team.Name
            if tn == "MTF (Nine-Tailed Fox)" then speed = 18
            elseif tn == "SCP"               then speed = 22
            elseif tn == "Chaos Insurgency"  then speed = 18
            end
        end
        hum.WalkSpeed = speed
    end)
end

-- ── Door system ─────────────────────────────────────────────
-- Doors created by FacilityGenerator have Name = "Door"
-- This loops over them and makes them open on touch.
local DOOR_COOLDOWN = 3   -- seconds before re-closing

local function setupDoors()
    -- Wait for the facility folder
    local facility = Workspace:WaitForChild("SCPFacility", 30)
    if not facility then
        warn("SCPFacility folder not found — run FacilityGenerator first.")
        return
    end

    local function initDoor(door)
        local originalCF    = door.CFrame
        local originalSize  = door.Size
        local isOpen        = false
        local debounce      = false

        door.Touched:Connect(function(hit)
            if debounce then return end
            local char = hit.Parent
            if not char:FindFirstChild("Humanoid") then return end

            debounce = true
            isOpen   = true

            -- Slide the door upward to open
            local tween = game:GetService("TweenService"):Create(
                door,
                TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                { CFrame = originalCF * CFrame.new(0, originalSize.Y, 0) }
            )
            tween:Play()

            task.wait(DOOR_COOLDOWN)

            -- Slide back down to close
            local closeTween = game:GetService("TweenService"):Create(
                door,
                TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
                { CFrame = originalCF }
            )
            closeTween:Play()
            closeTween.Completed:Wait()

            isOpen   = false
            debounce = false
        end)
    end

    -- Find all door parts recursively
    local function scanForDoors(parent)
        for _, obj in ipairs(parent:GetDescendants()) do
            if obj:IsA("Part") and obj.Name == "Door" then
                initDoor(obj)
            end
        end
    end
    scanForDoors(facility)
end

-- ── Round / escape win condition ─────────────────────────────
-- D-Class win by reaching the Surface area (Z < -200)
-- MTF win by eliminating all SCPs
-- SCPs win by eliminating all MTF + Scientists
-- Chaos wins by escorting D-Class to surface

local ROUND_TIME    = 600   -- 10-minute round
local roundActive   = false
local roundTimer    = 0

local RemoteEvent = Instance.new("RemoteEvent")
RemoteEvent.Name  = "RoundUpdate"
RemoteEvent.Parent = ReplicatedStorage

local function checkWinCondition()
    local alive = {
        dclass = 0, scientist = 0, mtf = 0, chaos = 0, scp = 0
    }

    for _, p in ipairs(Players:GetPlayers()) do
        local char = p.Character
        if char then
            local hum = char:FindFirstChild("Humanoid")
            if hum and hum.Health > 0 then
                local team = p.Team and p.Team.Name or ""
                if team == "D-Class"                  then alive.dclass     = alive.dclass + 1
                elseif team == "Scientist"             then alive.scientist  = alive.scientist + 1
                elseif team == "MTF (Nine-Tailed Fox)" then alive.mtf       = alive.mtf + 1
                elseif team == "Chaos Insurgency"      then alive.chaos     = alive.chaos + 1
                elseif team == "SCP"                   then alive.scp       = alive.scp + 1
                end
            end
        end
    end

    if alive.scp == 0 and (alive.mtf > 0 or alive.scientist > 0) then
        return "MTF"
    elseif alive.mtf == 0 and alive.scientist == 0 and alive.scp > 0 then
        return "SCP"
    end
    return nil
end

local function broadcastMessage(msg)
    for _, p in ipairs(Players:GetPlayers()) do
        RemoteEvent:FireClient(p, msg)
    end
    print("[ROUND]", msg)
end

local function startRound()
    roundActive = true
    roundTimer  = ROUND_TIME
    broadcastMessage("ROUND START — Containment breach detected.")

    while roundActive and roundTimer > 0 do
        task.wait(1)
        roundTimer = roundTimer - 1

        if roundTimer % 60 == 0 then
            broadcastMessage(string.format("TIME REMAINING: %d minutes", roundTimer / 60))
        end

        local winner = checkWinCondition()
        if winner then
            broadcastMessage(winner .. " wins the round!")
            roundActive = false
        end
    end

    if roundActive then
        broadcastMessage("TIME UP — CHAOS INSURGENCY wins by survival!")
    end

    -- Reset after 15 seconds
    task.wait(15)
    broadcastMessage("Restarting round in 5 seconds...")
    task.wait(5)

    for _, p in ipairs(Players:GetPlayers()) do
        p:LoadCharacter()
    end
    startRound()
end

-- ── Bootstrap ────────────────────────────────────────────────
setupTeams()
Players.PlayerAdded:Connect(onPlayerAdded)

task.delay(5, function()   -- give the facility time to generate
    setupDoors()
    if Players.MaxPlayers > 1 or #Players:GetPlayers() >= 1 then
        startRound()
    end
end)
