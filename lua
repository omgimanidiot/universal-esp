-- ================================================
--   ROBLOX ESP | Player + NPC
--   UI: Rayfield Library
--   Features: Box, Name, Health, Distance, Tracer
-- ================================================

-- ─── Clean old GUIs ───────────────────────────────────
local Players       = game:GetService("Players")
local LocalPlayer   = Players.LocalPlayer
for _, gui in pairs(LocalPlayer.PlayerGui:GetChildren()) do
    if gui.Name:find("Rayfield") then gui:Destroy() end
end
task.wait(0.15)

local Rayfield = loadstring(game:HttpGet("https://sirius.menu/rayfield"))()

-- ─── Services ─────────────────────────────────────────
local RunService    = game:GetService("RunService")
local Workspace     = game:GetService("Workspace")
local Camera        = Workspace.CurrentCamera

-- ═══════════════════════════════════════════════════════
--  SETTINGS
-- ═══════════════════════════════════════════════════════
local S = {
    -- Player ESP
    PlayerESP        = false,
    PlayerBox        = true,
    PlayerName       = true,
    PlayerHealth     = true,
    PlayerDistance   = true,
    PlayerTracer     = false,
    PlayerTeamCheck  = false,
    PlayerMaxDist    = 1000,
    PlayerBoxColor   = Color3.fromRGB(255, 50, 50),
    PlayerNameColor  = Color3.fromRGB(255, 255, 255),
    PlayerHealthColor= Color3.fromRGB(50, 255, 50),

    -- NPC ESP
    NpcESP           = false,
    NpcBox           = true,
    NpcName          = true,
    NpcHealth        = true,
    NpcDistance      = true,
    NpcTracer        = false,
    NpcMaxDist       = 500,
    NpcBoxColor      = Color3.fromRGB(255, 165, 0),
    NpcNameColor     = Color3.fromRGB(255, 255, 255),
    NpcHealthColor   = Color3.fromRGB(50, 255, 50),
}

-- ═══════════════════════════════════════════════════════
--  DRAWING POOL
-- ═══════════════════════════════════════════════════════

-- Each target gets a set of drawings
local function newDrawingSet()
    return {
        -- Box (4 lines)
        boxTop    = Drawing.new("Line"),
        boxBottom = Drawing.new("Line"),
        boxLeft   = Drawing.new("Line"),
        boxRight  = Drawing.new("Line"),
        -- Name
        name      = Drawing.new("Text"),
        -- Health bar background
        hpBg      = Drawing.new("Line"),
        -- Health bar fill
        hpFill    = Drawing.new("Line"),
        -- Health text
        hpText    = Drawing.new("Text"),
        -- Distance
        dist      = Drawing.new("Text"),
        -- Tracer
        tracer    = Drawing.new("Line"),
    }
end

local function hideSet(set)
    for _, d in pairs(set) do
        pcall(function() d.Visible = false end)
    end
end

local function removeSet(set)
    for _, d in pairs(set) do
        pcall(function() d:Remove() end)
    end
end

local function setupDrawings(set)
    -- Box lines
    for _, key in ipairs({"boxTop","boxBottom","boxLeft","boxRight"}) do
        set[key].Thickness = 1.5
        set[key].Visible   = false
    end
    -- Name
    set.name.Size             = 13
    set.name.Center           = true
    set.name.Outline          = true
    set.name.OutlineColor     = Color3.fromRGB(0,0,0)
    set.name.Visible          = false
    -- HP bg (grey line behind fill)
    set.hpBg.Thickness        = 4
    set.hpBg.Color            = Color3.fromRGB(30,30,30)
    set.hpBg.Visible          = false
    -- HP fill
    set.hpFill.Thickness      = 4
    set.hpFill.Visible        = false
    -- HP text
    set.hpText.Size           = 11
    set.hpText.Center         = true
    set.hpText.Outline        = true
    set.hpText.OutlineColor   = Color3.fromRGB(0,0,0)
    set.hpText.Visible        = false
    -- Distance
    set.dist.Size             = 11
    set.dist.Center           = true
    set.dist.Outline          = true
    set.dist.OutlineColor     = Color3.fromRGB(0,0,0)
    set.dist.Color            = Color3.fromRGB(200,200,200)
    set.dist.Visible          = false
    -- Tracer
    set.tracer.Thickness      = 1
    set.tracer.Visible        = false
end

-- ═══════════════════════════════════════════════════════
--  CORE UPDATE FUNCTION
-- ═══════════════════════════════════════════════════════

local function getHRP()
    local c = LocalPlayer.Character
    return c and c:FindFirstChild("HumanoidRootPart")
end

-- Health → color gradient green→yellow→red
local function hpColor(pct)
    pct = math.clamp(pct, 0, 1)
    if pct > 0.5 then
        local t = (pct - 0.5) * 2
        return Color3.fromRGB(
            math.floor((1-t)*255),
            255,
            0
        )
    else
        local t = pct * 2
        return Color3.fromRGB(
            255,
            math.floor(t*255),
            0
        )
    end
end

-- World → Screen with on-screen check
local function w2s(pos)
    local screen, inView = Camera:WorldToViewportPoint(pos)
    return Vector2.new(screen.X, screen.Y), inView, screen.Z
end

-- Get 2D bounding box — uses HRP + estimated character height
-- Much more reliable than scanning all parts (works on any NPC rig)
local function getCharBounds(char)
    -- Find HRP or any root part
    local hrp = char:FindFirstChild("HumanoidRootPart")
           or char:FindFirstChild("HRP")
           or char:FindFirstChild("Root")
           or char:FindFirstChild("Torso")
           or char:FindFirstChild("UpperTorso")

    if not hrp then
        -- Last resort: find any BasePart
        for _, p in pairs(char:GetDescendants()) do
            if p:IsA("BasePart") then hrp = p; break end
        end
    end
    if not hrp then return nil end

    -- Calculate actual vertical span from all parts
    local minY3D, maxY3D = hrp.Position.Y, hrp.Position.Y
    local minX3D, maxX3D = hrp.Position.X, hrp.Position.X
    local minZ3D, maxZ3D = hrp.Position.Z, hrp.Position.Z

    for _, part in pairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            local pos  = part.Position
            local half = part.Size * 0.5
            minY3D = math.min(minY3D, pos.Y - half.Y)
            maxY3D = math.max(maxY3D, pos.Y + half.Y)
            minX3D = math.min(minX3D, pos.X - half.X)
            maxX3D = math.max(maxX3D, pos.X + half.X)
            minZ3D = math.min(minZ3D, pos.Z - half.Z)
            maxZ3D = math.max(maxZ3D, pos.Z + half.Z)
        end
    end

    -- Project top and bottom centers to screen
    local cx = (minX3D + maxX3D) / 2
    local cz = (minZ3D + maxZ3D) / 2

    local topScreen,    topIn    = Camera:WorldToViewportPoint(Vector3.new(cx, maxY3D, cz))
    local bottomScreen, bottomIn = Camera:WorldToViewportPoint(Vector3.new(cx, minY3D, cz))

    if not (topIn or bottomIn) then return nil end
    if topScreen.Z < 0         then return nil end  -- behind camera

    -- Height in pixels
    local screenH = math.abs(bottomScreen.Y - topScreen.Y)
    if screenH < 5 then return nil end  -- too small to draw

    local screenW = screenH * 0.5  -- approximate width as half of height

    local midX = topScreen.X
    local minX = midX - screenW / 2
    local maxX = midX + screenW / 2
    local minY = topScreen.Y
    local maxY = bottomScreen.Y

    -- Ensure minY < maxY
    if minY > maxY then minY, maxY = maxY, minY end

    return minX, minY, maxX, maxY
end

-- Draw a box using 4 line drawings
local function drawBox(set, minX, minY, maxX, maxY, color)
    local tl = Vector2.new(minX, minY)
    local tr = Vector2.new(maxX, minY)
    local bl = Vector2.new(minX, maxY)
    local br = Vector2.new(maxX, maxY)

    set.boxTop.From    = tl; set.boxTop.To    = tr; set.boxTop.Color    = color; set.boxTop.Visible    = true
    set.boxBottom.From = bl; set.boxBottom.To = br; set.boxBottom.Color = color; set.boxBottom.Visible = true
    set.boxLeft.From   = tl; set.boxLeft.To   = bl; set.boxLeft.Color   = color; set.boxLeft.Visible   = true
    set.boxRight.From  = tr; set.boxRight.To  = br; set.boxRight.Color  = color; set.boxRight.Visible  = true
end

-- Main render function for any target (player or NPC)
local function renderTarget(set, char, hrpPos, label, hp, maxHp, dist, cfg)
    local myHRP = getHRP()
    local myPos = myHRP and myHRP.Position or Vector3.zero

    -- Distance gate
    if dist > cfg.maxDist then
        hideSet(set)
        return
    end

    -- Bounding box
    local minX, minY, maxX, maxY = getCharBounds(char)
    if not minX then
        hideSet(set)
        return
    end

    local w    = maxX - minX
    local h    = maxY - minY
    local midX = (minX + maxX) / 2
    local hpPct = hp / math.max(maxHp, 1)

    -- ── Box ───────────────────────────────────────────
    if cfg.box then
        drawBox(set, minX, minY, maxX, maxY, cfg.boxColor)
    else
        set.boxTop.Visible    = false
        set.boxBottom.Visible = false
        set.boxLeft.Visible   = false
        set.boxRight.Visible  = false
    end

    -- ── Name ──────────────────────────────────────────
    if cfg.name then
        set.name.Text     = label
        set.name.Color    = cfg.nameColor
        set.name.Position = Vector2.new(midX, minY - 16)
        set.name.Visible  = true
    else
        set.name.Visible = false
    end

    -- ── Health bar ────────────────────────────────────
    if cfg.health then
        local barX   = minX - 6
        local barTop = Vector2.new(barX, minY)
        local barBot = Vector2.new(barX, maxY)
        local fillBot = Vector2.new(barX, minY + h * (1 - hpPct))

        set.hpBg.From    = barTop
        set.hpBg.To      = barBot
        set.hpBg.Visible = true

        set.hpFill.From    = fillBot
        set.hpFill.To      = barBot
        set.hpFill.Color   = hpColor(hpPct)
        set.hpFill.Visible = true

        -- HP text
        set.hpText.Text     = math.floor(hp) .. "/" .. math.floor(maxHp)
        set.hpText.Color    = hpColor(hpPct)
        set.hpText.Position = Vector2.new(barX - 2, minY + h/2 - 6)
        set.hpText.Visible  = true
    else
        set.hpBg.Visible   = false
        set.hpFill.Visible = false
        set.hpText.Visible = false
    end

    -- ── Distance ──────────────────────────────────────
    if cfg.distance then
        set.dist.Text     = math.floor(dist) .. "m"
        set.dist.Position = Vector2.new(midX, maxY + 2)
        set.dist.Visible  = true
    else
        set.dist.Visible = false
    end

    -- ── Tracer ────────────────────────────────────────
    if cfg.tracer then
        set.tracer.From    = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y)
        set.tracer.To      = Vector2.new(midX, maxY)
        set.tracer.Color   = cfg.boxColor
        set.tracer.Visible = true
    else
        set.tracer.Visible = false
    end
end

-- ═══════════════════════════════════════════════════════
--  PLAYER ESP
-- ═══════════════════════════════════════════════════════
local playerSets = {}  -- [player] = drawingSet

local function cleanPlayerESP()
    for player, set in pairs(playerSets) do
        removeSet(set)
    end
    playerSets = {}
end

Players.PlayerRemoving:Connect(function(player)
    if playerSets[player] then
        removeSet(playerSets[player])
        playerSets[player] = nil
    end
end)

-- ═══════════════════════════════════════════════════════
--  NPC ESP
-- ═══════════════════════════════════════════════════════
local npcSets = {}  -- [model] = drawingSet

local function cleanNpcESP()
    for model, set in pairs(npcSets) do
        removeSet(set)
    end
    npcSets = {}
end

-- Build a fast lookup of all player characters so we can skip them
local function getPlayerChars()
    local chars = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then chars[p.Character] = true end
    end
    return chars
end

-- Recursively scan any Instance for Models that have a Humanoid
-- This handles NPCs nested inside sub-folders at any depth
local function findAllNPCs(root, playerChars, results, depth)
    depth = depth or 0
    if depth > 6 then return end  -- safety cap
    for _, child in ipairs(root:GetChildren()) do
        if child:IsA("Model") then
            if not playerChars[child] then
                local hum = child:FindFirstChildWhichIsA("Humanoid")
                local hrp = child:FindFirstChild("HumanoidRootPart")
                         or child:FindFirstChild("HRP")
                         or child:FindFirstChild("Root")
                         or child:FindFirstChild("Torso")
                if hum and hrp and hum.Health > 0 then
                    results[child] = {hum = hum, hrp = hrp}
                end
            end
        end
        -- Recurse into Folders and Models to find nested NPCs
        if child:IsA("Folder") or child:IsA("Model") then
            findAllNPCs(child, playerChars, results, depth + 1)
        end
    end
end

-- ═══════════════════════════════════════════════════════
--  RENDER LOOP
-- ═══════════════════════════════════════════════════════
RunService.RenderStepped:Connect(function()
    local myHRP = getHRP()
    local myPos = myHRP and myHRP.Position or Vector3.zero

    -- ────────────────────────────────────────
    --  PLAYER ESP
    -- ────────────────────────────────────────
    if S.PlayerESP then
        for _, player in ipairs(Players:GetPlayers()) do
            if player == LocalPlayer then continue end

            local char = player.Character
            local hrp  = char and char:FindFirstChild("HumanoidRootPart")
            local hum  = char and char:FindFirstChildWhichIsA("Humanoid")

            -- Team check
            if S.PlayerTeamCheck and player.Team == LocalPlayer.Team then
                if playerSets[player] then hideSet(playerSets[player]) end
                continue
            end

            if not (char and hrp and hum) or hum.Health <= 0 then
                if playerSets[player] then hideSet(playerSets[player]) end
                continue
            end

            -- Create set if missing
            if not playerSets[player] then
                playerSets[player] = newDrawingSet()
                setupDrawings(playerSets[player])
            end

            local dist = (hrp.Position - myPos).Magnitude

            renderTarget(
                playerSets[player],
                char,
                hrp.Position,
                player.DisplayName ~= "" and player.DisplayName or player.Name,
                hum.Health,
                hum.MaxHealth,
                dist,
                {
                    maxDist  = S.PlayerMaxDist,
                    box      = S.PlayerBox,
                    name     = S.PlayerName,
                    health   = S.PlayerHealth,
                    distance = S.PlayerDistance,
                    tracer   = S.PlayerTracer,
                    boxColor  = S.PlayerBoxColor,
                    nameColor = S.PlayerNameColor,
                }
            )
        end

        -- Hide sets for players that left / died
        for player, set in pairs(playerSets) do
            if not Players:FindFirstChild(player.Name) then
                removeSet(set)
                playerSets[player] = nil
            end
        end
    else
        -- ESP disabled — hide all
        for _, set in pairs(playerSets) do hideSet(set) end
    end

    -- ────────────────────────────────────────
    --  NPC ESP
    -- ────────────────────────────────────────
    if S.NpcESP then
        local playerChars = getPlayerChars()
        local foundNPCs   = {}

        -- Deep scan entire workspace for any Model with a Humanoid
        findAllNPCs(Workspace, playerChars, foundNPCs)

        for model, data in pairs(foundNPCs) do
            local hum = data.hum
            local hrp = data.hrp

            -- Safety: verify still valid this frame
            if not (model and model.Parent) then continue end
            if not (hum and hum.Parent)     then continue end
            if hum.Health <= 0              then continue end

            local dist = (hrp.Position - myPos).Magnitude

            -- Create drawing set on first sight
            if not npcSets[model] then
                npcSets[model] = newDrawingSet()
                setupDrawings(npcSets[model])
            end

            renderTarget(
                npcSets[model],
                model,
                hrp.Position,
                model.Name,
                hum.Health,
                hum.MaxHealth,
                dist,
                {
                    maxDist   = S.NpcMaxDist,
                    box       = S.NpcBox,
                    name      = S.NpcName,
                    health    = S.NpcHealth,
                    distance  = S.NpcDistance,
                    tracer    = S.NpcTracer,
                    boxColor  = S.NpcBoxColor,
                    nameColor = S.NpcNameColor,
                }
            )
        end

        -- Clean up sets for NPCs no longer found / dead / removed
        for model, set in pairs(npcSets) do
            if not foundNPCs[model] then
                -- Either dead, removed, or became a player char
                local hum = model and model:FindFirstChildWhichIsA("Humanoid")
                if not model or not model.Parent or not hum or hum.Health <= 0 then
                    removeSet(set)
                    npcSets[model] = nil
                else
                    hideSet(set)
                end
            end
        end
    else
        for _, set in pairs(npcSets) do hideSet(set) end
    end
end)

-- ═══════════════════════════════════════════════════════
--  RAYFIELD UI
-- ═══════════════════════════════════════════════════════
local Window = Rayfield:CreateWindow({
    Name            = "ESP Hub | Roblox",
    Icon            = 0,
    LoadingTitle    = "ESP Hub",
    LoadingSubtitle = "Player + NPC ESP loading...",
    Theme           = "Default",
    ConfigurationSaving = { Enabled = false },
    KeySystem       = false,
})

-- ══════════════════════════════════════
--  TAB 1 — PLAYER ESP
-- ══════════════════════════════════════
local PlayerTab = Window:CreateTab("Player ESP", "users")

PlayerTab:CreateSection("Master Switch")

PlayerTab:CreateToggle({
    Name = "Enable Player ESP",
    CurrentValue = false, Flag = "PlayerESP",
    Callback = function(v)
        S.PlayerESP = v
        if not v then
            for _, set in pairs(playerSets) do hideSet(set) end
        end
        Rayfield:Notify({
            Title   = v and "👁 Player ESP ON" or "👁 Player ESP OFF",
            Content = v and "Rendering all players." or "Player ESP hidden.",
            Duration = 2,
        })
    end,
})

PlayerTab:CreateSection("Render Options")

PlayerTab:CreateToggle({
    Name = "Box ESP", CurrentValue = true, Flag = "PBox",
    Callback = function(v) S.PlayerBox = v end,
})

PlayerTab:CreateToggle({
    Name = "Name ESP", CurrentValue = true, Flag = "PName",
    Callback = function(v) S.PlayerName = v end,
})

PlayerTab:CreateToggle({
    Name = "Health Bar", CurrentValue = true, Flag = "PHealth",
    Callback = function(v) S.PlayerHealth = v end,
})

PlayerTab:CreateToggle({
    Name = "Distance", CurrentValue = true, Flag = "PDist",
    Callback = function(v) S.PlayerDistance = v end,
})

PlayerTab:CreateToggle({
    Name = "Tracer Line", CurrentValue = false, Flag = "PTracer",
    Callback = function(v) S.PlayerTracer = v end,
})

PlayerTab:CreateToggle({
    Name = "Team Check (skip teammates)", CurrentValue = false, Flag = "PTeam",
    Callback = function(v) S.PlayerTeamCheck = v end,
})

PlayerTab:CreateSection("Distance")

PlayerTab:CreateSlider({
    Name = "Max Render Distance",
    Range = {50, 2000}, Increment = 50, Suffix = "m",
    CurrentValue = 1000, Flag = "PMaxDist",
    Callback = function(v) S.PlayerMaxDist = v end,
})

PlayerTab:CreateSection("Colors")

PlayerTab:CreateColorPicker({
    Name = "Box Color",
    Color = Color3.fromRGB(255, 50, 50),
    Flag  = "PBoxColor",
    Callback = function(v) S.PlayerBoxColor = v end,
})

PlayerTab:CreateColorPicker({
    Name = "Name Color",
    Color = Color3.fromRGB(255, 255, 255),
    Flag  = "PNameColor",
    Callback = function(v) S.PlayerNameColor = v end,
})

-- ══════════════════════════════════════
--  TAB 2 — NPC ESP
-- ══════════════════════════════════════
local NpcTab = Window:CreateTab("NPC ESP", "cpu")

NpcTab:CreateSection("Master Switch")

NpcTab:CreateToggle({
    Name = "Enable NPC ESP",
    CurrentValue = false, Flag = "NpcESP",
    Callback = function(v)
        S.NpcESP = v
        if not v then
            for _, set in pairs(npcSets) do hideSet(set) end
        end
        Rayfield:Notify({
            Title   = v and "👁 NPC ESP ON" or "👁 NPC ESP OFF",
            Content = v and "Rendering all NPCs in workspace." or "NPC ESP hidden.",
            Duration = 2,
        })
    end,
})

NpcTab:CreateSection("Render Options")

NpcTab:CreateToggle({
    Name = "Box ESP", CurrentValue = true, Flag = "NBox",
    Callback = function(v) S.NpcBox = v end,
})

NpcTab:CreateToggle({
    Name = "Name ESP", CurrentValue = true, Flag = "NName",
    Callback = function(v) S.NpcName = v end,
})

NpcTab:CreateToggle({
    Name = "Health Bar", CurrentValue = true, Flag = "NHealth",
    Callback = function(v) S.NpcHealth = v end,
})

NpcTab:CreateToggle({
    Name = "Distance", CurrentValue = true, Flag = "NDist",
    Callback = function(v) S.NpcDistance = v end,
})

NpcTab:CreateToggle({
    Name = "Tracer Line", CurrentValue = false, Flag = "NTracer",
    Callback = function(v) S.NpcTracer = v end,
})

NpcTab:CreateSection("Distance")

NpcTab:CreateSlider({
    Name = "Max Render Distance",
    Range = {50, 2000}, Increment = 50, Suffix = "m",
    CurrentValue = 500, Flag = "NMaxDist",
    Callback = function(v) S.NpcMaxDist = v end,
})

NpcTab:CreateSection("Colors")

NpcTab:CreateColorPicker({
    Name = "Box Color",
    Color = Color3.fromRGB(255, 165, 0),
    Flag  = "NBoxColor",
    Callback = function(v) S.NpcBoxColor = v end,
})

NpcTab:CreateColorPicker({
    Name = "Name Color",
    Color = Color3.fromRGB(255, 255, 255),
    Flag  = "NNameColor",
    Callback = function(v) S.NpcNameColor = v end,
})

-- ══════════════════════════════════════
--  TAB 3 — SETTINGS
-- ══════════════════════════════════════
local SettingsTab = Window:CreateTab("Settings", "settings")

SettingsTab:CreateSection("Quick Toggle")

SettingsTab:CreateButton({
    Name = "Enable ALL ESP",
    Callback = function()
        S.PlayerESP = true; S.NpcESP = true
        Rayfield:Notify({Title="✅ All ESP ON",Content="Player + NPC ESP enabled.",Duration=3})
    end,
})

SettingsTab:CreateButton({
    Name = "Disable ALL ESP",
    Callback = function()
        S.PlayerESP = false; S.NpcESP = false
        for _, set in pairs(playerSets) do hideSet(set) end
        for _, set in pairs(npcSets)   do hideSet(set) end
        Rayfield:Notify({Title="❌ All ESP OFF",Content="All ESP disabled.",Duration=3})
    end,
})

SettingsTab:CreateButton({
    Name = "Clear All Drawings",
    Callback = function()
        cleanPlayerESP()
        cleanNpcESP()
        Rayfield:Notify({Title="🗑 Cleared",Content="All ESP drawings removed.",Duration=3})
    end,
})

SettingsTab:CreateSection("Box Style")

SettingsTab:CreateSlider({
    Name = "Box Line Thickness",
    Range = {1, 5}, Increment = 1, Suffix = "px",
    CurrentValue = 2, Flag = "BoxThick",
    Callback = function(v)
        -- Update all existing drawing sets
        for _, set in pairs(playerSets) do
            for _, key in ipairs({"boxTop","boxBottom","boxLeft","boxRight"}) do
                set[key].Thickness = v
            end
        end
        for _, set in pairs(npcSets) do
            for _, key in ipairs({"boxTop","boxBottom","boxLeft","boxRight"}) do
                set[key].Thickness = v
            end
        end
    end,
})

SettingsTab:CreateSection("Info")

SettingsTab:CreateButton({
    Name = "Print ESP Stats (Console)",
    Callback = function()
        local pCount = 0; for _ in pairs(playerSets) do pCount = pCount + 1 end
        local nCount = 0; for _ in pairs(npcSets)    do nCount = nCount + 1 end
        local msg = "Player sets: "..pCount.." | NPC sets: "..nCount
        print("[ESP Hub] "..msg)
        Rayfield:Notify({Title="ESP Stats",Content=msg,Duration=4})
    end,
})

-- ─── Done ─────────────────────────────────────────────
Rayfield:Notify({
    Title   = "👁 ESP Hub Loaded!",
    Content = "Go to Player ESP or NPC ESP tab to enable.",
    Duration = 5,
    Image   = 4483362458,
})

print("[ESP Hub] Loaded. Player ESP + NPC ESP ready.")
