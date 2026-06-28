-- ============================================================
--  SCP FOUNDATION HUD  (LocalScript)
--  Place this in StarterPlayerScripts or StarterGui
-- ============================================================

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")

local player = Players.LocalPlayer
local gui    = Instance.new("ScreenGui")
gui.Name     = "SCPGui"
gui.ResetOnSpawn = false
gui.Parent   = player:WaitForChild("PlayerGui")

-- ── Role badge (top-left) ────────────────────────────────────
local roleBadge = Instance.new("Frame")
roleBadge.Name            = "RoleBadge"
roleBadge.Size            = UDim2.new(0, 220, 0, 50)
roleBadge.Position        = UDim2.new(0, 12, 0, 12)
roleBadge.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
roleBadge.BackgroundTransparency = 0.3
roleBadge.BorderSizePixel = 0
roleBadge.Parent          = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent       = roleBadge

local roleLabel = Instance.new("TextLabel")
roleLabel.Size              = UDim2.new(1, 0, 1, 0)
roleLabel.BackgroundTransparency = 1
roleLabel.TextColor3        = Color3.fromRGB(220, 220, 220)
roleLabel.Font              = Enum.Font.GothamBold
roleLabel.TextSize          = 15
roleLabel.Text              = "ROLE: —"
roleLabel.Parent            = roleBadge

-- ── Announcement bar (top-centre) ───────────────────────────
local annFrame = Instance.new("Frame")
annFrame.Name            = "Announcement"
annFrame.Size            = UDim2.new(0, 500, 0, 42)
annFrame.Position        = UDim2.new(0.5, -250, 0, 12)
annFrame.BackgroundColor3 = Color3.fromRGB(180, 20, 20)
annFrame.BackgroundTransparency = 0.15
annFrame.BorderSizePixel = 0
annFrame.Visible         = false
annFrame.Parent          = gui

local annCorner = Instance.new("UICorner")
annCorner.CornerRadius = UDim.new(0, 6)
annCorner.Parent       = annFrame

local annLabel = Instance.new("TextLabel")
annLabel.Size              = UDim2.new(1, -12, 1, 0)
annLabel.Position          = UDim2.new(0, 6, 0, 0)
annLabel.BackgroundTransparency = 1
annLabel.TextColor3        = Color3.fromRGB(255, 255, 255)
annLabel.Font              = Enum.Font.GothamBold
annLabel.TextSize          = 16
annLabel.Text              = ""
annLabel.Parent            = annFrame

-- ── HP bar (bottom-left) ─────────────────────────────────────
local hpFrame = Instance.new("Frame")
hpFrame.Size             = UDim2.new(0, 220, 0, 36)
hpFrame.Position         = UDim2.new(0, 12, 1, -52)
hpFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 20)
hpFrame.BackgroundTransparency = 0.3
hpFrame.BorderSizePixel  = 0
hpFrame.Parent           = gui

local hpCorner = Instance.new("UICorner")
hpCorner.CornerRadius = UDim.new(0, 6)
hpCorner.Parent       = hpFrame

local hpBg = Instance.new("Frame")
hpBg.Size            = UDim2.new(0.9, 0, 0, 10)
hpBg.Position        = UDim2.new(0.05, 0, 0.6, 0)
hpBg.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
hpBg.BorderSizePixel = 0
hpBg.Parent          = hpFrame

local hpCorner2 = Instance.new("UICorner")
hpCorner2.CornerRadius = UDim.new(0, 4)
hpCorner2.Parent       = hpBg

local hpBar = Instance.new("Frame")
hpBar.Size            = UDim2.new(1, 0, 1, 0)
hpBar.BackgroundColor3 = Color3.fromRGB(50, 200, 80)
hpBar.BorderSizePixel = 0
hpBar.Parent          = hpBg

local hpCorner3 = Instance.new("UICorner")
hpCorner3.CornerRadius = UDim.new(0, 4)
hpCorner3.Parent       = hpBar

local hpText = Instance.new("TextLabel")
hpText.Size              = UDim2.new(1, 0, 0.55, 0)
hpText.BackgroundTransparency = 1
hpText.TextColor3        = Color3.fromRGB(220, 220, 220)
hpText.Font              = Enum.Font.Gotham
hpText.TextSize          = 13
hpText.Text              = "HP: 100"
hpText.TextXAlignment    = Enum.TextXAlignment.Left
hpText.Position          = UDim2.new(0.05, 0, 0, 0)
hpText.Parent            = hpFrame

-- ── Announcement helper ──────────────────────────────────────
local function showAnnouncement(msg, duration)
    annLabel.Text   = msg
    annFrame.Visible = true
    task.delay(duration or 5, function()
        annFrame.Visible = false
    end)
end

-- ── Round update listener ────────────────────────────────────
local remoteEvent = ReplicatedStorage:WaitForChild("RoundUpdate", 15)
if remoteEvent then
    remoteEvent.OnClientEvent:Connect(function(msg)
        showAnnouncement(msg, 6)
    end)
end

-- ── Live HUD update ──────────────────────────────────────────
RunService.Heartbeat:Connect(function()
    local char = player.Character
    if not char then return end

    -- Role badge
    local team = player.Team
    roleLabel.Text = "ROLE: " .. (team and team.Name or "NONE")
    if team then
        roleBadge.BackgroundColor3 = team.TeamColor.Color
    end

    -- HP bar
    local hum = char:FindFirstChild("Humanoid")
    if hum then
        local pct = math.clamp(hum.Health / hum.MaxHealth, 0, 1)
        hpBar.Size = UDim2.new(pct, 0, 1, 0)
        hpText.Text = string.format("HP: %d / %d", math.floor(hum.Health), hum.MaxHealth)

        if pct > 0.6 then
            hpBar.BackgroundColor3 = Color3.fromRGB(50, 200, 80)
        elseif pct > 0.3 then
            hpBar.BackgroundColor3 = Color3.fromRGB(230, 160, 30)
        else
            hpBar.BackgroundColor3 = Color3.fromRGB(210, 40, 40)
        end
    end
end)
