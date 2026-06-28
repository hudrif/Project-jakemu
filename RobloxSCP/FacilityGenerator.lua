-- ============================================================
--  SCP FOUNDATION FACILITY GENERATOR
--  Place this Script inside ServerScriptService.
--  Run the game once to build the map, then stop play-test,
--  right-click the Workspace geometry and save to file.
--  Delete this script afterwards.
-- ============================================================

local Workspace = game:GetService("Workspace")
local Lighting  = game:GetService("Lighting")

-- ── Constants ────────────────────────────────────────────────
local H   = 12   -- room ceiling height (studs)
local W   = 1    -- wall / floor slab thickness
local GS  = 10   -- base grid step
local Y0  = 0    -- ground floor Y

-- ── Zone colours ────────────────────────────────────────────
local ZONE_COLOR = {
    EZ  = Color3.fromRGB(50,  110, 200),   -- blue
    LCZ = Color3.fromRGB(50,  160,  60),   -- green
    HCZ = Color3.fromRGB(200, 100,  20),   -- orange
    SRF = Color3.fromRGB(90,  160,  90),   -- surface green
}

local C = {
    wall     = Color3.fromRGB(160, 162, 165),
    floor    = Color3.fromRGB(210, 212, 215),
    ceil     = Color3.fromRGB(175, 177, 180),
    metal    = Color3.fromRGB(100, 110, 120),
    glass    = Color3.fromRGB(160, 215, 245),
    contain  = Color3.fromRGB( 55,  58,  62),
    neon     = Color3.fromRGB(240, 245, 200),
    red      = Color3.fromRGB(200,  35,  35),
    black    = Color3.fromRGB( 20,  20,  20),
    white    = Color3.fromRGB(245, 245, 245),
}

-- ── Folder helpers ───────────────────────────────────────────
local function makeFolder(name, parent)
    local f = Instance.new("Folder")
    f.Name   = name
    f.Parent = parent or Workspace
    return f
end

local ROOT     = makeFolder("SCPFacility")
local ZONE_EZ  = makeFolder("EntranceZone",        ROOT)
local ZONE_LCZ = makeFolder("LightContainment",    ROOT)
local ZONE_HCZ = makeFolder("HeavyContainment",    ROOT)
local ZONE_SRF = makeFolder("Surface",             ROOT)
local ZONE_CK  = makeFolder("Checkpoints",         ROOT)

-- ── Part factory ─────────────────────────────────────────────
local function P(props, parent)
    local p = Instance.new("Part")
    p.Anchored     = true
    p.CanCollide   = true
    p.CastShadow   = true
    p.Name         = props.name  or "Part"
    p.Size         = props.size  or Vector3.new(4,4,4)
    p.Color        = props.color or C.wall
    p.Material     = props.mat   or Enum.Material.SmoothPlastic
    if props.pos then
        p.CFrame = CFrame.new(props.pos)
    elseif props.cf then
        p.CFrame = props.cf
    end
    if props.alpha then p.Transparency = props.alpha end
    p.Parent = parent or ROOT
    return p
end

-- ── Neon light panel on ceiling ──────────────────────────────
local function ceilLight(x, z, parent, bright)
    bright = bright or 1.5
    local lp = P({
        name  = "LightPanel",
        size  = Vector3.new(4, 0.15, 2),
        pos   = Vector3.new(x, Y0 + H - 0.2, z),
        color = C.neon,
        mat   = Enum.Material.Neon,
    }, parent)
    local pl = Instance.new("PointLight")
    pl.Brightness = bright
    pl.Range      = 28
    pl.Color      = Color3.fromRGB(220, 225, 195)
    pl.Parent     = lp
end

-- ── Zone stripe (coloured floor/wall border) ─────────────────
local function zoneStripe(x, z, len, axis, zoneColor, parent)
    local sx = axis == "X" and len or 0.5
    local sz = axis == "Z" and len or 0.5
    P({
        name  = "ZoneStripe",
        size  = Vector3.new(sx, 0.2, sz),
        pos   = Vector3.new(x, Y0 + 0.1, z),
        color = zoneColor,
        mat   = Enum.Material.Neon,
        alpha = 0,
    }, parent)
end

-- ── BOX ROOM ─────────────────────────────────────────────────
-- Builds floor, ceiling, and 4 walls for an axis-aligned box.
-- cx,cy,cz = centre of floor slab; sx,sz = interior footprint
local function buildRoom(cx, cy, cz, sx, sz, colors, parent)
    local wc = (colors and colors.wall)    or C.wall
    local fc = (colors and colors.floor)   or C.floor
    local cc = (colors and colors.ceil)    or C.ceil
    -- floor
    P({ name="Floor",   size=Vector3.new(sx, W, sz), pos=Vector3.new(cx, cy,       cz), color=fc, mat=Enum.Material.SmoothPlastic }, parent)
    -- ceiling
    P({ name="Ceiling", size=Vector3.new(sx, W, sz), pos=Vector3.new(cx, cy+H,     cz), color=cc }, parent)
    -- north (+Z)
    P({ name="WallN",   size=Vector3.new(sx, H, W),  pos=Vector3.new(cx, cy+H/2, cz+sz/2), color=wc }, parent)
    -- south (-Z)
    P({ name="WallS",   size=Vector3.new(sx, H, W),  pos=Vector3.new(cx, cy+H/2, cz-sz/2), color=wc }, parent)
    -- east  (+X)
    P({ name="WallE",   size=Vector3.new(W, H, sz),  pos=Vector3.new(cx+sx/2, cy+H/2, cz), color=wc }, parent)
    -- west  (-X)
    P({ name="WallW",   size=Vector3.new(W, H, sz),  pos=Vector3.new(cx-sx/2, cy+H/2, cz), color=wc }, parent)
end

-- ── CORRIDOR ─────────────────────────────────────────────────
-- axis: "X" or "Z".  cx,cz = centre of corridor.
local function buildCorridor(cx, cy, cz, length, width, axis, colors, parent)
    local sx = axis == "X" and length or width
    local sz = axis == "Z" and length or width
    buildRoom(cx, cy, cz, sx, sz, colors, parent)
end

-- ── DOOR FRAME ───────────────────────────────────────────────
-- Creates a door opening (two vertical pillars + lintel).
-- axis: "X" door opening faces X, "Z" faces Z
local function buildDoorFrame(cx, cy, cz, axis, frameColor, parent)
    frameColor = frameColor or C.metal
    local dw, dh, dt = 8, 9, W+0.5   -- door width, height, frame depth
    local pillarSX = axis == "X" and dt or dw + 2
    local pillarSZ = axis == "Z" and dt or dw + 2

    -- left pillar
    P({ name="FrameL", size=Vector3.new(axis=="X" and dt or 1.5, H, axis=="Z" and dt or 1.5),
        pos = Vector3.new(cx - (axis=="X" and 0 or (dw/2+0.75)), cy+H/2, cz - (axis=="Z" and 0 or (dw/2+0.75))),
        color=frameColor, mat=Enum.Material.Metal }, parent)
    -- right pillar
    P({ name="FrameR", size=Vector3.new(axis=="X" and dt or 1.5, H, axis=="Z" and dt or 1.5),
        pos = Vector3.new(cx + (axis=="X" and 0 or (dw/2+0.75)), cy+H/2, cz + (axis=="Z" and 0 or (dw/2+0.75))),
        color=frameColor, mat=Enum.Material.Metal }, parent)
    -- lintel
    P({ name="Lintel", size=Vector3.new(axis=="X" and dt or dw+3, H-dh, axis=="Z" and dt or dw+3),
        pos = Vector3.new(cx, cy + dh + (H-dh)/2, cz),
        color=frameColor, mat=Enum.Material.Metal }, parent)
    -- door panel (closed, semi-transparent to show position)
    P({ name="Door", size=Vector3.new(axis=="X" and 0.5 or dw, dh, axis=="Z" and 0.5 or dw),
        pos = Vector3.new(cx, cy+dh/2, cz),
        color = frameColor, mat=Enum.Material.Metal, alpha=0.3 }, parent)
end

-- ── CONTAINMENT CELL ─────────────────────────────────────────
-- Heavy reinforced cell with observation window.
-- openDir: which side the door is on ("N","S","E","W")
local function buildContainmentCell(cx, cy, cz, sx, sz, openDir, label, parent)
    local cc = C.contain
    local folder = makeFolder("Cell_" .. label, parent)

    -- floor / ceiling
    P({ name="Floor",   size=Vector3.new(sx, W, sz), pos=Vector3.new(cx, cy,   cz), color=Color3.fromRGB(80,82,85), mat=Enum.Material.SmoothPlastic }, folder)
    P({ name="Ceiling", size=Vector3.new(sx, W, sz), pos=Vector3.new(cx, cy+H, cz), color=cc }, folder)

    -- walls (skip the open side for door)
    local walls = {
        N = { size=Vector3.new(sx, H, W), pos=Vector3.new(cx, cy+H/2, cz+sz/2) },
        S = { size=Vector3.new(sx, H, W), pos=Vector3.new(cx, cy+H/2, cz-sz/2) },
        E = { size=Vector3.new(W, H, sz), pos=Vector3.new(cx+sx/2, cy+H/2, cz) },
        W = { size=Vector3.new(W, H, sz), pos=Vector3.new(cx-sx/2, cy+H/2, cz) },
    }
    for dir, w in pairs(walls) do
        if dir ~= openDir then
            P({ name="Wall_"..dir, size=w.size, pos=w.pos, color=cc, mat=Enum.Material.SmoothPlastic }, folder)
        else
            -- observation window beside door opening
            local winsz
            if dir == "N" or dir == "S" then
                winsz = Vector3.new(sx*0.3, 3, W)
            else
                winsz = Vector3.new(W, 3, sz*0.3)
            end
            P({ name="ObsWindow", size=winsz, pos=w.pos, color=C.glass, mat=Enum.Material.Glass, alpha=0.4 }, folder)
        end
    end

    -- SCP number plate on wall
    local plateDir = openDir == "N" and "S" or (openDir == "S" and "N" or (openDir == "E" and "W" or "E"))
    local pw = walls[plateDir]
    P({ name="SCP_Label_"..label, size=Vector3.new(3, 1.5, 0.2),
        pos = Vector3.new(pw.pos.X, cy + 5, pw.pos.Z),
        color=C.red, mat=Enum.Material.Neon }, folder)

    -- ceiling light
    ceilLight(cx, cz, folder, 1)
end

-- ── CHECKPOINT GATE ──────────────────────────────────────────
local function buildCheckpoint(cx, cy, cz, axis, fromZone, toZone, parent)
    local folder = makeFolder(fromZone .. "_to_" .. toZone, parent)
    local zc     = ZONE_COLOR[toZone] or C.metal

    -- room box
    buildRoom(cx, cy, cz, 20, 20, { wall=C.black, floor=Color3.fromRGB(20,20,20), ceil=C.black }, folder)

    -- zone stripe on floor
    zoneStripe(cx, cz, 16, "X", zc, folder)
    zoneStripe(cx, cz, 16, "Z", ZONE_COLOR[fromZone] or C.metal, folder)

    -- gate bars (visual)
    for i = -1, 1 do
        P({ name="GateBar", size=Vector3.new(0.5, H, 0.5),
            pos=Vector3.new(cx + i*4, cy+H/2, cz - 6),
            color=zc, mat=Enum.Material.Metal }, folder)
        P({ name="GateBar", size=Vector3.new(0.5, H, 0.5),
            pos=Vector3.new(cx + i*4, cy+H/2, cz + 6),
            color=zc, mat=Enum.Material.Metal }, folder)
    end

    -- keycard scanner stand
    P({ name="Scanner", size=Vector3.new(0.5, 3, 0.5),
        pos=Vector3.new(cx + 5, cy + 1.5, cz - 4),
        color=zc, mat=Enum.Material.Neon }, folder)

    -- overhead sign
    P({ name="ZoneSign", size=Vector3.new(12, 2, 0.3),
        pos=Vector3.new(cx, cy + H - 1, cz),
        color=zc, mat=Enum.Material.Neon, alpha=0.1 }, folder)

    ceilLight(cx - 5, cz, folder)
    ceilLight(cx + 5, cz, folder)
end

-- ============================================================
--  SURFACE
-- ============================================================
local function buildSurface()
    local f = ZONE_SRF
    local baseZ = -240

    -- Outdoor ground (large flat slab)
    P({ name="Ground", size=Vector3.new(300, 2, 200), pos=Vector3.new(0, -1, baseZ+100),
        color=Color3.fromRGB(80,100,60), mat=Enum.Material.Grass }, f)

    -- Main building exterior
    buildRoom(0, Y0, baseZ+30, 60, 60, { wall=Color3.fromRGB(140,140,145), floor=C.floor, ceil=C.ceil }, f)

    -- Guard post left
    buildRoom(-35, Y0, baseZ+10, 14, 14, { wall=C.wall, floor=C.floor, ceil=C.ceil }, f)
    ceilLight(-35, baseZ+10, f)

    -- Guard post right
    buildRoom(35, Y0, baseZ+10, 14, 14, { wall=C.wall, floor=C.floor, ceil=C.ceil }, f)
    ceilLight(35, baseZ+10, f)

    -- Gate barrier
    P({ name="Gate_L", size=Vector3.new(20, 6, 1), pos=Vector3.new(-20, Y0+3, baseZ-10),
        color=C.metal, mat=Enum.Material.Metal }, f)
    P({ name="Gate_R", size=Vector3.new(20, 6, 1), pos=Vector3.new(20,  Y0+3, baseZ-10),
        color=C.metal, mat=Enum.Material.Metal }, f)

    -- Helipad
    P({ name="Helipad_Base", size=Vector3.new(30, 0.5, 30), pos=Vector3.new(80, Y0, baseZ+80),
        color=Color3.fromRGB(50,50,55), mat=Enum.Material.SmoothPlastic }, f)
    P({ name="Helipad_H",    size=Vector3.new(14, 0.1, 14), pos=Vector3.new(80, Y0+0.4, baseZ+80),
        color=Color3.fromRGB(200,200,0), mat=Enum.Material.Neon }, f)

    -- Entrance stairs / ramp
    for i = 0, 3 do
        P({ name="Ramp_"..i, size=Vector3.new(20, W, 4),
            pos=Vector3.new(0, Y0 - i*0.5, baseZ+2 - i*4),
            color=Color3.fromRGB(120,120,125) }, f)
    end

    -- Flood lights on poles
    for _, xp in ipairs({-50, 50}) do
        P({ name="LightPole", size=Vector3.new(0.5, 20, 0.5), pos=Vector3.new(xp, Y0+10, baseZ+50),
            color=C.metal, mat=Enum.Material.Metal }, f)
        local sp = Instance.new("SpotLight")
        sp.Brightness = 5
        sp.Range = 60
        sp.Angle = 60
        sp.Color = Color3.fromRGB(240,240,200)
        sp.Face  = Enum.NormalId.Bottom
        sp.Parent = P({ name="FloodLight", size=Vector3.new(1,0.5,1),
            pos=Vector3.new(xp, Y0+19, baseZ+50), color=C.neon, mat=Enum.Material.Neon }, f)
    end
end

-- ============================================================
--  ENTRANCE ZONE  (Z: -200 → -80)
-- ============================================================
local function buildEZ()
    local f   = ZONE_EZ
    local zc  = ZONE_COLOR.EZ
    local EZ0 = -200   -- north end
    local EZ1 = -80    -- south end (merges into LCZ checkpoint)

    -- Main corridor (runs Z axis, centred on X=0)
    buildCorridor(0, Y0, (EZ0+EZ1)/2, math.abs(EZ1-EZ0), 16, "Z",
        { wall=C.wall, floor=C.floor, ceil=C.ceil }, f)
    zoneStripe(0, (EZ0+EZ1)/2, math.abs(EZ1-EZ0), "Z", zc, f)

    -- Ceiling lights every 20 studs along corridor
    for z = EZ0+10, EZ1-10, 20 do
        ceilLight(0, z, f)
    end

    -- ── Admin Office Wing (east side) ──────────────────────
    local adminF = makeFolder("AdminOffices", f)
    buildRoom(55, Y0, -170, 70, 40, { wall=C.wall, floor=Color3.fromRGB(200,195,185) }, adminF)
    ceilLight(40, -170, adminF)
    ceilLight(70, -170, adminF)

    -- Office partitions (desks implied by low dividers)
    for i = 0, 1 do
        P({ name="Partition_"..i, size=Vector3.new(0.5, 5, 35),
            pos=Vector3.new(42 + i*16, Y0+2.5, -170), color=C.metal }, adminF)
    end

    -- Director's Office (north-east corner)
    buildRoom(80, Y0, -140, 28, 24, { wall=Color3.fromRGB(150,130,110) }, makeFolder("DirectorOffice", f))
    ceilLight(80, -140, f, 1)

    -- ── Cafeteria (west side) ───────────────────────────────
    local cafF = makeFolder("Cafeteria", f)
    buildRoom(-55, Y0, -155, 70, 50, { wall=C.wall, floor=Color3.fromRGB(210,205,190) }, cafF)
    ceilLight(-40, -155, cafF)
    ceilLight(-70, -155, cafF)

    -- Tables
    for tx = -75, -35, 14 do
        for tz = -165, -145, 10 do
            P({ name="Table", size=Vector3.new(8, 2, 4), pos=Vector3.new(tx, Y0+1, tz),
                color=Color3.fromRGB(160,120,80), mat=Enum.Material.WoodPlanks }, cafF)
        end
    end

    -- ── Armory (east, mid) ──────────────────────────────────
    local armF = makeFolder("Armory", f)
    buildRoom(50, Y0, -120, 36, 28, { wall=Color3.fromRGB(70,70,75), floor=Color3.fromRGB(60,60,65) }, armF)
    ceilLight(50, -120, armF, 2)

    -- Gun racks (visual pillars)
    for i = -1, 1 do
        P({ name="Rack_"..i, size=Vector3.new(0.5, 8, 20),
            pos=Vector3.new(38 + i*6, Y0+4, -120), color=C.metal }, armF)
    end

    -- ── Briefing Room (west, mid) ───────────────────────────
    local brF = makeFolder("BriefingRoom", f)
    buildRoom(-50, Y0, -120, 36, 28, { wall=C.wall }, brF)
    ceilLight(-50, -120, brF)

    -- Projector screen
    P({ name="Screen", size=Vector3.new(20, 8, 0.3), pos=Vector3.new(-50, Y0+6, -133),
        color=C.white, mat=Enum.Material.SmoothPlastic }, brF)

    -- Door frames connecting wings to corridor
    buildDoorFrame( 8, Y0, -170, "X", zc, f)  -- admin east
    buildDoorFrame(-8, Y0, -155, "X", zc, f)  -- cafeteria west
    buildDoorFrame( 8, Y0, -120, "X", zc, f)  -- armory east
    buildDoorFrame(-8, Y0, -120, "X", zc, f)  -- briefing west

    -- Spawn points (MTF / D-class separated)
    local sp = Instance.new("SpawnLocation")
    sp.Name     = "MTF_Spawn"
    sp.Size     = Vector3.new(4,1,4)
    sp.CFrame   = CFrame.new(0, Y0+0.5, -195)
    sp.BrickColor = BrickColor.new("Bright blue")
    sp.Neutral  = false
    sp.TeamColor = BrickColor.new("Bright blue")
    sp.Parent   = ZONE_EZ
end

-- ============================================================
--  LIGHT CONTAINMENT ZONE  (Z: -80 → 60)
-- ============================================================
local function buildLCZ()
    local f   = ZONE_LCZ
    local zc  = ZONE_COLOR.LCZ
    local LZ0 = -80
    local LZ1 =  60

    -- Main corridor
    buildCorridor(0, Y0, (LZ0+LZ1)/2, math.abs(LZ1-LZ0), 16, "Z",
        { wall=C.wall, floor=Color3.fromRGB(200,205,200), ceil=C.ceil }, f)
    zoneStripe(0, (LZ0+LZ1)/2, math.abs(LZ1-LZ0), "Z", zc, f)

    for z = LZ0+10, LZ1-10, 20 do
        ceilLight(0, z, f)
    end

    -- ── SCP-173 Containment ─────────────────────────────────
    local s173 = makeFolder("SCP173_Containment", f)
    buildContainmentCell(55, Y0, -50, 30, 30, "W", "173", s173)
    -- Access corridor to cell
    buildCorridor(28, Y0, -50, 20, 12, "X", { wall=C.wall }, s173)
    buildDoorFrame(8, Y0, -50, "X", zc, s173)

    -- ── SCP-049 Containment ─────────────────────────────────
    local s049 = makeFolder("SCP049_Containment", f)
    buildContainmentCell(-55, Y0, -50, 28, 28, "E", "049", s049)
    buildCorridor(-28, Y0, -50, 20, 12, "X", { wall=C.wall }, s049)
    buildDoorFrame(-8, Y0, -50, "X", zc, s049)

    -- ── Medical Bay ────────────────────────────────────────
    local medF = makeFolder("MedicalBay", f)
    buildRoom(55, Y0, 10, 40, 36, { wall=C.white, floor=Color3.fromRGB(235,235,240) }, medF)
    ceilLight(40, 10, medF, 2)
    ceilLight(65, 10, medF, 2)

    -- Medical beds
    for i = -1, 1 do
        P({ name="Bed_"..i, size=Vector3.new(4, 2, 8), pos=Vector3.new(40 + i*12, Y0+1, 10),
            color=C.white, mat=Enum.Material.SmoothPlastic }, medF)
    end
    buildDoorFrame(8, Y0, 10, "X", zc, medF)

    -- ── Scientist Quarters ─────────────────────────────────
    local sqF = makeFolder("ScientistQuarters", f)
    buildRoom(-55, Y0, 10, 40, 36, { wall=Color3.fromRGB(200,195,185) }, sqF)
    ceilLight(-40, 10, sqF)
    ceilLight(-65, 10, sqF)

    -- Bunk dividers
    for i = -1, 1 do
        P({ name="Bunk_"..i, size=Vector3.new(35, 0.3, 4),
            pos=Vector3.new(-55, Y0 + 2 + i*2.5, 10), color=C.metal }, sqF)
    end
    buildDoorFrame(-8, Y0, 10, "X", zc, sqF)

    -- ── SCP-106 Ante-chamber ───────────────────────────────
    local s106 = makeFolder("SCP106_Antechamber", f)
    buildContainmentCell(55, Y0, 45, 30, 26, "W", "106", s106)
    buildCorridor(28, Y0, 45, 20, 12, "X", { wall=C.contain }, s106)
    buildDoorFrame(8, Y0, 45, "X", zc, s106)

    -- D-class spawn
    local sp = Instance.new("SpawnLocation")
    sp.Name     = "DClass_Spawn"
    sp.Size     = Vector3.new(4,1,4)
    sp.CFrame   = CFrame.new(-6, Y0+0.5, -75)
    sp.BrickColor = BrickColor.new("Bright orange")
    sp.Neutral  = false
    sp.TeamColor = BrickColor.new("Bright orange")
    sp.Parent   = ZONE_LCZ
end

-- ============================================================
--  HEAVY CONTAINMENT ZONE  (Z: 80 → 230)
-- ============================================================
local function buildHCZ()
    local f   = ZONE_HCZ
    local zc  = ZONE_COLOR.HCZ
    local HZ0 =  80
    local HZ1 = 230

    -- Main corridor
    buildCorridor(0, Y0, (HZ0+HZ1)/2, math.abs(HZ1-HZ0), 18, "Z",
        { wall=Color3.fromRGB(90,92,95), floor=Color3.fromRGB(80,82,85), ceil=Color3.fromRGB(85,88,90) }, f)
    zoneStripe(0, (HZ0+HZ1)/2, math.abs(HZ1-HZ0), "Z", zc, f)

    for z = HZ0+15, HZ1-15, 25 do
        ceilLight(0, z, f, 1.2)
    end

    -- ── SCP-096 Containment  (large square cell) ───────────
    local s096 = makeFolder("SCP096_Containment", f)
    buildContainmentCell(65, Y0, 110, 50, 50, "W", "096", s096)
    buildCorridor(30, Y0, 110, 30, 14, "X", { wall=C.contain }, s096)
    buildDoorFrame(9, Y0, 110, "X", zc, s096)

    -- ── SCP-682 Reinforced Cell ────────────────────────────
    local s682 = makeFolder("SCP682_Containment", f)
    buildContainmentCell(-65, Y0, 110, 50, 40, "E", "682", s682)
    buildCorridor(-30, Y0, 110, 30, 14, "X", { wall=C.contain }, s682)
    buildDoorFrame(-9, Y0, 110, "X", zc, s682)

    -- Extra reinforcement pillars on 682
    for _, xp in ipairs({-85, -65, -45}) do
        P({ name="Pillar", size=Vector3.new(3, H, 3), pos=Vector3.new(xp, Y0+H/2, 110),
            color=C.black, mat=Enum.Material.Metal }, s682)
    end

    -- ── Server Room ────────────────────────────────────────
    local srvF = makeFolder("ServerRoom", f)
    buildRoom(-60, Y0, 165, 44, 36, { wall=Color3.fromRGB(40,40,45), floor=Color3.fromRGB(30,30,35) }, srvF)
    ceilLight(-55, 165, srvF, 2)
    ceilLight(-75, 165, srvF, 2)

    -- Server racks
    for i = -2, 2 do
        P({ name="Rack_"..i, size=Vector3.new(2, 10, 28),
            pos=Vector3.new(-48 + i*8, Y0+5, 165),
            color=Color3.fromRGB(20,20,25), mat=Enum.Material.Metal }, srvF)
        P({ name="RackLight_"..i, size=Vector3.new(1.5, 0.3, 24),
            pos=Vector3.new(-48 + i*8, Y0+4, 165),
            color=Color3.fromRGB(0,200,100), mat=Enum.Material.Neon }, srvF)
    end
    buildDoorFrame(-9, Y0, 165, "X", zc, srvF)

    -- ── Warhead Silo Access ────────────────────────────────
    local warF = makeFolder("WarheadAccess", f)
    buildRoom(60, Y0, 195, 36, 26, { wall=Color3.fromRGB(80,30,30), floor=Color3.fromRGB(60,20,20) }, warF)
    ceilLight(60, 195, warF, 2)

    P({ name="WarheadTerminal", size=Vector3.new(6, 4, 2),
        pos=Vector3.new(60, Y0+2, 182),
        color=C.red, mat=Enum.Material.Neon }, warF)
    buildDoorFrame(9, Y0, 195, "X", zc, warF)

    -- ── Tesla Gate (before exit north) ─────────────────────
    local tgF = makeFolder("TeslaGate", f)
    buildRoom(0, Y0, 210, 18, 20, { wall=C.black, floor=C.black, ceil=C.black }, tgF)

    -- Gate coils
    for _, xp in ipairs({-7, 7}) do
        P({ name="Coil", size=Vector3.new(1.5, H+2, 1.5), pos=Vector3.new(xp, Y0+H/2+1, 210),
            color=Color3.fromRGB(0,180,255), mat=Enum.Material.Neon }, tgF)
    end
    -- Lightning arc (visual bar)
    P({ name="Arc", size=Vector3.new(14, 0.3, 0.3), pos=Vector3.new(0, Y0+H-1, 210),
        color=Color3.fromRGB(120,220,255), mat=Enum.Material.Neon, alpha=0.2 }, tgF)
end

-- ============================================================
--  CHECKPOINTS
-- ============================================================
local function buildCheckpoints()
    -- EZ → LCZ  (Z = -70)
    buildCheckpoint(0, Y0, -70, "Z", "EZ", "LCZ", ZONE_CK)
    -- LCZ → HCZ (Z = 70)
    buildCheckpoint(0, Y0,  70, "Z", "LCZ", "HCZ", ZONE_CK)
end

-- ============================================================
--  ENVIRONMENT / LIGHTING
-- ============================================================
local function setupLighting()
    Lighting.Brightness          = 0.5
    Lighting.GlobalShadows       = true
    Lighting.Ambient             = Color3.fromRGB(20, 22, 28)
    Lighting.OutdoorAmbient      = Color3.fromRGB(50, 60, 70)
    Lighting.FogColor            = Color3.fromRGB(15, 15, 20)
    Lighting.FogStart            = 80
    Lighting.FogEnd              = 300
    Lighting.ClockTime           = 0   -- midnight (underground feel)

    -- Slight atmosphere post-process
    local atm = Instance.new("Atmosphere")
    atm.Density   = 0.4
    atm.Offset    = 0.1
    atm.Color     = Color3.fromRGB(150,160,175)
    atm.Parent    = Lighting
end

-- ============================================================
--  BUILD EVERYTHING
-- ============================================================
setupLighting()
buildSurface()
buildEZ()
buildCheckpoints()
buildLCZ()
buildHCZ()

print("SCP Facility built successfully!")
print("Zones generated: Surface | EZ | LCZ | HCZ")
print("Rooms: Admin, Cafeteria, Armory, Briefing, Medical, Quarters, Server, Warhead")
print("Containment: SCP-173 | SCP-049 | SCP-106 | SCP-096 | SCP-682")
