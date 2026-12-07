--[[
VERON HUB v2.4 MOBILE ULTIMATE
by veron2high
Single-file Roblox UI / session companion.
Designed for mobile-first use and best-effort executor UI compatibility.

Safety / compatibility notes:
- This build provides player lookup, profile cards, session tracking, server info,
  notifications, waypoints, camera follow, UI customization, and local UI controls.
- Local movement controls are best-effort client-side helpers and may be reset by a game.
- Teleport requests do not bypass server authority or game protections.
- Visible-player markers use occluded highlights; they do not reveal players through walls.
]]

local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local HttpService = game:GetService("HttpService")
local LocalPlayer = Players.LocalPlayer

local VERSION = "2.4"
local startedAt = os.clock()
local logs = {}
local waypoints = {}
local selectedPlayer = nil
local following = false
local minimized = false
local currentTheme = "Violet"
local uiScale = 1
local accent = Color3.fromRGB(160, 105, 255)

local function log(msg)
    local stamp = os.date("%H:%M:%S")
    table.insert(logs, 1, "[" .. stamp .. "] " .. tostring(msg))
    if #logs > 80 then table.remove(logs) end
end

local function notify(title, message)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = title, Text = message, Duration = 3
        })
    end)
    log(title .. ": " .. message)
end

local function getGuiParent()
    local ok, hui = pcall(function()
        if typeof(gethui) == "function" then return gethui() end
    end)
    if ok and hui then return hui end
    local ok2, core = pcall(function()
        return game:GetService("CoreGui")
    end)
    if ok2 and core then return core end
    return LocalPlayer:WaitForChild("PlayerGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "VERON_HUB_v24"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local parent = getGuiParent()
pcall(function() gui.Parent = parent end)
if not gui.Parent then
    gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

local function corner(obj, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius or 10)
    c.Parent = obj
    return c
end

local function stroke(obj, color, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or accent
    s.Transparency = transparency or 0.55
    s.Thickness = 1
    s.Parent = obj
    return s
end

local function make(class, props, parentObj)
    local obj = Instance.new(class)
    for k, v in pairs(props or {}) do
        obj[k] = v
    end
    obj.Parent = parentObj
    return obj
end

local camera = workspace.CurrentCamera
local viewport = camera and camera.ViewportSize or Vector2.new(800, 600)
local compact = viewport.X < 700
local mainWidth = math.clamp(viewport.X - 24, 320, 590)
local mainHeight = math.clamp(viewport.Y - 90, 300, 390)
local sidebarWidth = compact and 94 or 132
local main = make("Frame", {
    Name = "Main", Size = UDim2.fromOffset(mainWidth, mainHeight),
    Position = UDim2.new(0.5, -mainWidth/2, 0.5, -mainHeight/2),
    BackgroundColor3 = Color3.fromRGB(17, 17, 25),
    BorderSizePixel = 0, ClipsDescendants = true
}, gui)
corner(main, 14)
stroke(main, accent, 0.35)

local scale = Instance.new("UIScale")
scale.Scale = uiScale
scale.Parent = main

local top = make("Frame", {
    Size = UDim2.new(1, 0, 0, 48),
    BackgroundColor3 = Color3.fromRGB(25, 23, 37),
    BorderSizePixel = 0
}, main)
corner(top, 14)

make("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(15, 5),
    Size = UDim2.new(1, -160, 0, 22), Font = Enum.Font.GothamBold,
    Text = "VERON HUB", TextSize = 17, TextColor3 = Color3.fromRGB(245, 240, 255),
    TextXAlignment = Enum.TextXAlignment.Left
}, top)
make("TextLabel", {
    BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 26),
    Size = UDim2.new(1, -160, 0, 14), Font = Enum.Font.Gotham,
    Text = "ULTIMATE EDITION  •  v" .. VERSION .. "  •  veron2high",
    TextSize = 9, TextColor3 = Color3.fromRGB(160, 150, 180),
    TextXAlignment = Enum.TextXAlignment.Left
}, top)

local function topButton(text, x, callback)
    local b = make("TextButton", {
        Size = UDim2.fromOffset(30, 28), Position = UDim2.new(1, x, 0, 10),
        BackgroundColor3 = Color3.fromRGB(42, 37, 58), Text = text,
        TextColor3 = Color3.fromRGB(245,245,255), TextSize = 14,
        Font = Enum.Font.GothamBold, BorderSizePixel = 0
    }, top)
    corner(b, 8)
    b.MouseButton1Click:Connect(callback)
end

local reopen = make("TextButton", {
    Name = "Reopen", Size = UDim2.fromOffset(54, 54),
    Position = UDim2.new(1, -72, 0.5, -27),
    BackgroundColor3 = Color3.fromRGB(35, 27, 55),
    Text = "V", TextColor3 = Color3.fromRGB(255,255,255),
    Font = Enum.Font.GothamBlack, TextSize = 22,
    Visible = false, BorderSizePixel = 0
}, gui)
corner(reopen, 18)
stroke(reopen, accent, 0.2)

topButton("—", -76, function()
    minimized = true
    main.Visible = false
    reopen.Visible = true
end)
topButton("×", -40, function()
    following = false
    gui:Destroy()
end)
reopen.MouseButton1Click:Connect(function()
    minimized = false
    main.Visible = true
    reopen.Visible = false
end)

-- Drag support for touch and mouse.
local dragging, dragInput, dragStart, startPos
top.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        startPos = main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
top.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end)
UIS.InputChanged:Connect(function(input)
    if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.Touch) then
        local delta = input.Position - dragStart
        main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
            startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

local sidebar = make("Frame", {
    Position = UDim2.fromOffset(10, 58), Size = UDim2.new(0, sidebarWidth, 1, -68),
    BackgroundColor3 = Color3.fromRGB(22, 21, 31), BorderSizePixel = 0
}, main)
corner(sidebar, 10)

local content = make("Frame", {
    Position = UDim2.fromOffset(sidebarWidth + 20, 58), Size = UDim2.new(1, -(sidebarWidth + 30), 1, -68),
    BackgroundColor3 = Color3.fromRGB(21, 20, 30), BorderSizePixel = 0
}, main)
corner(content, 10)

local navLayout = make("UIListLayout", {
    Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder
}, sidebar)
make("UIPadding", {
    PaddingTop = UDim.new(0, 9), PaddingLeft = UDim.new(0, 8),
    PaddingRight = UDim.new(0, 8)
}, sidebar)

local pages, navButtons = {}, {}
local function page(name)
    local f = make("ScrollingFrame", {
        Name = name, Size = UDim2.fromScale(1,1),
        BackgroundTransparency = 1, BorderSizePixel = 0,
        ScrollBarThickness = 3, ScrollBarImageColor3 = accent,
        CanvasSize = UDim2.new(0,0,0,0), Visible = false
    }, content)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12),
        PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12)
    }, f)
    local layout = make("UIListLayout", {
        Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder
    }, f)
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        f.CanvasSize = UDim2.new(0,0,0,layout.AbsoluteContentSize.Y + 24)
    end)
    pages[name] = f
    return f
end

local function showPage(name)
    for n, p in pairs(pages) do p.Visible = (n == name) end
    for n, b in pairs(navButtons) do
        b.BackgroundColor3 = n == name and Color3.fromRGB(65, 48, 94) or Color3.fromRGB(34, 31, 45)
    end
end

local function nav(name)
    local b = make("TextButton", {
        Size = UDim2.new(1,0,0,31), BackgroundColor3 = Color3.fromRGB(34,31,45),
        Text = name, TextColor3 = Color3.fromRGB(225,220,240),
        Font = Enum.Font.GothamSemibold, TextSize = 11, BorderSizePixel = 0
    }, sidebar)
    corner(b, 7)
    b.MouseButton1Click:Connect(function() showPage(name) end)
    navButtons[name] = b
end

local function label(parentObj, text, height)
    return make("TextLabel", {
        Size = UDim2.new(1,0,0,height or 25), BackgroundTransparency = 1,
        Text = text, TextColor3 = Color3.fromRGB(239,235,250),
        Font = Enum.Font.GothamBold, TextSize = 13,
        TextXAlignment = Enum.TextXAlignment.Left
    }, parentObj)
end

local function info(parentObj, text, height)
    return make("TextLabel", {
        Size = UDim2.new(1,0,0,height or 34), BackgroundTransparency = 1,
        Text = text, TextWrapped = true, TextColor3 = Color3.fromRGB(165,160,180),
        Font = Enum.Font.Gotham, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top
    }, parentObj)
end

local function button(parentObj, text, callback, height)
    local b = make("TextButton", {
        Size = UDim2.new(1,0,0,height or 32), BackgroundColor3 = Color3.fromRGB(43,37,59),
        Text = text, TextColor3 = Color3.fromRGB(245,240,255),
        Font = Enum.Font.GothamSemibold, TextSize = 11, BorderSizePixel = 0
    }, parentObj)
    corner(b, 8)
    b.MouseButton1Click:Connect(callback)
    return b
end

local function textbox(parentObj, placeholder)
    local t = make("TextBox", {
        Size = UDim2.new(1,0,0,32), BackgroundColor3 = Color3.fromRGB(31,29,42),
        Text = "", PlaceholderText = placeholder, PlaceholderColor3 = Color3.fromRGB(130,125,145),
        TextColor3 = Color3.fromRGB(245,240,255), Font = Enum.Font.Gotham,
        TextSize = 11, ClearTextOnFocus = false, BorderSizePixel = 0
    }, parentObj)
    corner(t, 8)
    return t
end

for _, name in ipairs({"Home","Player","Movement","Teleport","Session","Settings","Compat","Logs"}) do
    nav(name)
    page(name)
end

-- HOME
local home = pages.Home
label(home, "Welcome back, " .. LocalPlayer.DisplayName)
info(home, "VERON HUB v" .. VERSION .. " • Mobile-first companion UI")
local homeStatus = info(home, "Status: Ready", 25)
button(home, "Refresh Session Info", function()
    homeStatus.Text = "Place ID: " .. tostring(game.PlaceId) .. "  |  Players: " .. #Players:GetPlayers()
    log("Session information refreshed")
end)
button(home, "Open Secret Room", function()
    notify("VERON SECRET ROOM", "You found the hidden room 👀")
    info(home, "Secret room unlocked: stay curious, stay classy.", 24)
end)

-- PLAYER
local playerPage = pages.Player
label(playerPage, "Player Directory")
info(playerPage, "Search by username or display name. Select a player to view their public in-session profile.")
local search = textbox(playerPage, "Search player...")
local playerList = make("Frame", {
    Size = UDim2.new(1,0,0,128), BackgroundColor3 = Color3.fromRGB(27,25,38), BorderSizePixel = 0
}, playerPage)
corner(playerList, 8)
local playerLayout = make("UIListLayout", {Padding=UDim.new(0,4)}, playerList)
make("UIPadding", {PaddingTop=UDim.new(0,6),PaddingLeft=UDim.new(0,6),PaddingRight=UDim.new(0,6)}, playerList)
local profile = make("Frame", {
    Size = UDim2.new(1,0,0,106), BackgroundColor3 = Color3.fromRGB(29,27,42), BorderSizePixel = 0
}, playerPage)
corner(profile, 8)
local avatar = make("ImageLabel", {
    Position=UDim2.fromOffset(9,9), Size=UDim2.fromOffset(76,76),
    BackgroundColor3=Color3.fromRGB(45,40,60), Image="", BorderSizePixel=0
}, profile)
corner(avatar, 10)
local profileText = make("TextLabel", {
    Position=UDim2.fromOffset(94,10), Size=UDim2.new(1,-103,0,82),
    BackgroundTransparency=1, Text="No player selected",
    TextColor3=Color3.fromRGB(235,230,245), Font=Enum.Font.Gotham,
    TextSize=10, TextWrapped=true, TextXAlignment=Enum.TextXAlignment.Left,
    TextYAlignment=Enum.TextYAlignment.Top
}, profile)

local function selectPlayer(plr)
    selectedPlayer = plr
    if not plr then return end
    local ok, image = pcall(function()
        return Players:GetUserThumbnailAsync(plr.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size150x150)
    end)
    avatar.Image = ok and image or ""
    profileText.Text = "Display: " .. plr.DisplayName .. "\nUser: @" .. plr.Name ..
        "\nUserId: " .. tostring(plr.UserId) .. "\nAccount age: " .. tostring(plr.AccountAge) .. " days"
    log("Selected player @" .. plr.Name)
end

local function rebuildPlayers()
    for _, child in ipairs(playerList:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local q = string.lower(search.Text)
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and (q == "" or string.find(string.lower(plr.Name), q, 1, true)
            or string.find(string.lower(plr.DisplayName), q, 1, true)) then
            local b = make("TextButton", {
                Size=UDim2.new(1,-12,0,34), BackgroundColor3=Color3.fromRGB(42,37,56),
                Text=plr.DisplayName .. "  (@" .. plr.Name .. ")",
                TextColor3=Color3.fromRGB(235,230,245), Font=Enum.Font.Gotham,
                TextSize=10, BorderSizePixel=0
            }, playerList)
            corner(b, 6)
            b.MouseButton1Click:Connect(function() selectPlayer(plr) end)
        end
    end
end
search:GetPropertyChangedSignal("Text"):Connect(rebuildPlayers)
Players.PlayerAdded:Connect(function(p) log(p.Name .. " joined"); rebuildPlayers() end)
Players.PlayerRemoving:Connect(function(p)
    log(p.Name .. " left")
    if selectedPlayer == p then selectedPlayer = nil; profileText.Text = "Selected player left the server"; avatar.Image = "" end
    rebuildPlayers()
end)
rebuildPlayers()

-- MOVEMENT: local character controls. Games may override these values server-side.
local movement = pages.Movement
label(movement, "Movement Controls")
info(movement, "Local character controls for testing. Some experiences may reset or block client-side changes; no anti-cheat bypass is included.")

local function getCharacterParts()
    local char = LocalPlayer.Character
    if not char then return nil end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local root = char:FindFirstChild("HumanoidRootPart")
    if not hum or not root then return nil end
    return char, hum, root
end

local speedValue = 16
local jumpValue = 50
local flyEnabled = false
local flyVelocity, flyGyro
local flyUp = false
local flyDown = false
local noclipEnabled = false
local noclipCache = {}
local espEnabled = false
local espObjects = {}

local speedLabel = info(movement, "WalkSpeed: 16", 22)
local jumpLabel = info(movement, "JumpPower: 50", 22)

button(movement, "Speed +", function()
    speedValue = math.clamp(speedValue + 4, 16, 100)
    local _, hum = getCharacterParts()
    if hum then hum.WalkSpeed = speedValue end
    speedLabel.Text = "WalkSpeed: " .. speedValue
    log("WalkSpeed set to " .. speedValue)
end)
button(movement, "Speed -", function()
    speedValue = math.clamp(speedValue - 4, 8, 100)
    local _, hum = getCharacterParts()
    if hum then hum.WalkSpeed = speedValue end
    speedLabel.Text = "WalkSpeed: " .. speedValue
    log("WalkSpeed set to " .. speedValue)
end)
button(movement, "Jump +", function()
    jumpValue = math.clamp(jumpValue + 10, 25, 150)
    local _, hum = getCharacterParts()
    if hum then
        pcall(function() hum.UseJumpPower = true; hum.JumpPower = jumpValue end)
    end
    jumpLabel.Text = "JumpPower: " .. jumpValue
end)
button(movement, "Jump -", function()
    jumpValue = math.clamp(jumpValue - 10, 25, 150)
    local _, hum = getCharacterParts()
    if hum then
        pcall(function() hum.UseJumpPower = true; hum.JumpPower = jumpValue end)
    end
    jumpLabel.Text = "JumpPower: " .. jumpValue
end)

local flyStatus = info(movement, "Fly: OFF", 22)
local flyControls = make("Frame", {
    Size=UDim2.new(1,0,0,42), BackgroundTransparency=1
}, movement)
local upButton = make("TextButton", {
    Size=UDim2.new(0.48,0,1,0), Position=UDim2.new(0,0,0,0),
    BackgroundColor3=Color3.fromRGB(55,45,78), Text="▲  HOLD TO RISE",
    TextColor3=Color3.fromRGB(255,255,255), Font=Enum.Font.GothamBold,
    TextSize=10, BorderSizePixel=0
}, flyControls)
corner(upButton, 8)
local downButton = make("TextButton", {
    Size=UDim2.new(0.48,0,1,0), Position=UDim2.new(0.52,0,0,0),
    BackgroundColor3=Color3.fromRGB(55,45,78), Text="▼  HOLD TO DESCEND",
    TextColor3=Color3.fromRGB(255,255,255), Font=Enum.Font.GothamBold,
    TextSize=10, BorderSizePixel=0
}, flyControls)
corner(downButton, 8)

local function setHold(buttonObject, flagName)
    buttonObject.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            if flagName == "up" then flyUp = true else flyDown = true end
        end
    end)
    buttonObject.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            if flagName == "up" then flyUp = false else flyDown = false end
        end
    end)
end
setHold(upButton, "up")
setHold(downButton, "down")

local function stopFly()
    flyEnabled = false
    flyUp, flyDown = false, false
    if flyVelocity then flyVelocity:Destroy(); flyVelocity = nil end
    if flyGyro then flyGyro:Destroy(); flyGyro = nil end
    local _, hum = getCharacterParts()
    if hum then hum.PlatformStand = false end
    flyStatus.Text = "Fly: OFF"
end

local function startFly()
    local _, hum, root = getCharacterParts()
    if not root then notify("Fly", "Character belum siap"); return end
    stopFly()
    flyEnabled = true
    flyVelocity = Instance.new("BodyVelocity")
    flyVelocity.Name = "VERON_FlyVelocity"
    flyVelocity.MaxForce = Vector3.new(1e6,1e6,1e6)
    flyVelocity.P = 1e4
    flyVelocity.Velocity = Vector3.zero
    flyVelocity.Parent = root
    flyGyro = Instance.new("BodyGyro")
    flyGyro.Name = "VERON_FlyGyro"
    flyGyro.MaxTorque = Vector3.new(1e6,1e6,1e6)
    flyGyro.P = 1e4
    flyGyro.CFrame = root.CFrame
    flyGyro.Parent = root
    hum.PlatformStand = false
    flyStatus.Text = "Fly: ON • use thumbstick + up/down"
    log("Fly enabled")
end

button(movement, "Toggle Fly", function()
    if flyEnabled then stopFly(); log("Fly disabled") else startFly() end
end)

button(movement, "Toggle Noclip (local)", function()
    local char = LocalPlayer.Character
    if not char then return end
    noclipEnabled = not noclipEnabled
    if noclipEnabled then
        table.clear(noclipCache)
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                noclipCache[part] = part.CanCollide
                part.CanCollide = false
            end
        end
        notify("Noclip", "Local collision disabled")
    else
        for part, oldValue in pairs(noclipCache) do
            if part and part.Parent then part.CanCollide = oldValue end
        end
        table.clear(noclipCache)
        notify("Noclip", "Collision restored")
    end
end)

local function clearESP()
    for plr, highlight in pairs(espObjects) do
        if highlight then highlight:Destroy() end
        espObjects[plr] = nil
    end
end
local function refreshESP()
    clearESP()
    if not espEnabled then return end
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LocalPlayer and plr.Character then
            local h = Instance.new("Highlight")
            h.Name = "VERON_VisiblePlayerMarker"
            h.Adornee = plr.Character
            h.DepthMode = Enum.HighlightDepthMode.Occluded
            h.FillColor = Color3.fromRGB(160,105,255)
            h.OutlineColor = Color3.fromRGB(235,220,255)
            h.FillTransparency = 0.78
            h.OutlineTransparency = 0.12
            h.Parent = gui
            espObjects[plr] = h
        end
    end
end
button(movement, "Toggle Visible Player ESP", function()
    espEnabled = not espEnabled
    refreshESP()
    notify("Visible ESP", espEnabled and "Enabled (visible players only)" or "Disabled")
end)

RunService.Heartbeat:Connect(function()
    if flyEnabled and flyVelocity and flyGyro then
        local _, hum, root = getCharacterParts()
        if not root then stopFly(); return end
        local cam = workspace.CurrentCamera
        local direction = hum.MoveDirection
        local vertical = (flyUp and 1 or 0) - (flyDown and 1 or 0)
        local look = cam and cam.CFrame.LookVector or root.CFrame.LookVector
        local flatLook = Vector3.new(look.X, 0, look.Z)
        if flatLook.Magnitude > 0.01 then
            flyGyro.CFrame = CFrame.lookAt(root.Position, root.Position + flatLook.Unit)
        end
        flyVelocity.Velocity = direction * 55 + Vector3.new(0, vertical * 45, 0)
    end
    if noclipEnabled then
        local char = LocalPlayer.Character
        if char then
            for _, part in ipairs(char:GetDescendants()) do
                if part:IsA("BasePart") then part.CanCollide = false end
            end
        end
    end
end)

Players.PlayerAdded:Connect(function(plr)
    plr.CharacterAdded:Connect(function()
        task.wait(1)
        if espEnabled then refreshESP() end
    end)
end)
Players.PlayerRemoving:Connect(function(plr)
    if espObjects[plr] then espObjects[plr]:Destroy(); espObjects[plr] = nil end
end)

LocalPlayer.CharacterAdded:Connect(function()
    task.wait(1)
    local _, hum = getCharacterParts()
    if hum then
        hum.WalkSpeed = speedValue
        pcall(function() hum.UseJumpPower = true; hum.JumpPower = jumpValue end)
    end
    if flyEnabled then startFly() end
    if espEnabled then refreshESP() end
end)

-- TELEPORT
local tp = pages.Teleport
label(tp, "Teleport & Waypoints")
info(tp, "Save your current position as a local waypoint. Player teleport is available only through the game's supported teleport mechanics.")
local waypointName = textbox(tp, "Waypoint name")
local waypointList = make("Frame", {
    Size=UDim2.new(1,0,0,116), BackgroundColor3=Color3.fromRGB(27,25,38), BorderSizePixel=0
}, tp)
corner(waypointList, 8)
make("UIListLayout", {Padding=UDim.new(0,4)}, waypointList)
make("UIPadding", {PaddingTop=UDim.new(0,6),PaddingLeft=UDim.new(0,6),PaddingRight=UDim.new(0,6)}, waypointList)
local function refreshWaypoints()
    for _, c in ipairs(waypointList:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
    for i, wp in ipairs(waypoints) do
        button(waypointList, wp.name .. "  •  " .. tostring(math.floor(wp.position.X)) .. ", " ..
            tostring(math.floor(wp.position.Y)) .. ", " .. tostring(math.floor(wp.position.Z)), function()
            notify("Waypoint", "Saved coordinate selected. Use the game's supported navigation/teleport.")
            log("Selected waypoint " .. wp.name)
        end, 26)
    end
end
button(tp, "Save Current Position", function()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then notify("Waypoint", "Character not ready"); return end
    local name = waypointName.Text ~= "" and waypointName.Text or ("Waypoint " .. (#waypoints + 1))
    table.insert(waypoints, {name=name, position=root.Position})
    refreshWaypoints()
    log("Saved waypoint " .. name)
    notify("Waypoint Saved", name)
end)
button(tp, "Player Teleport Request", function()
    if not selectedPlayer then notify("Teleport", "Select a player in Player tab first"); return end
    notify("Teleport Request", "@" .. selectedPlayer.Name .. " selected. This hub cannot force server-side teleport.")
end)
refreshWaypoints()

-- SESSION
local session = pages.Session
label(session, "Session Tracker")
local sessionInfo = info(session, "Loading session data...", 74)
local function updateSession()
    local elapsed = math.floor(os.clock() - startedAt)
    local ping = "N/A"
    pcall(function()
        local item = Stats.Network.ServerStatsItem["Data Ping"]
        ping = tostring(math.floor(item:GetValue())) .. " ms"
    end)
    local fps = "N/A"
    sessionInfo.Text = "Play time: " .. math.floor(elapsed/60) .. "m " .. (elapsed%60) .. "s" ..
        "\nPlayers: " .. #Players:GetPlayers() .. "/" .. Players.MaxPlayers ..
        "\nPing: " .. ping .. "\nPlace ID: " .. game.PlaceId ..
        "\nJob ID: " .. string.sub(game.JobId, 1, 18) .. "..."
end
button(session, "Refresh Live Monitor", updateSession)
button(session, "Copy Job ID", function()
    if typeof(setclipboard) == "function" then
        pcall(setclipboard, game.JobId)
        notify("Copied", "Job ID copied")
    else
        notify("Clipboard", "Clipboard API unavailable in this environment")
    end
end)
button(session, "Session Summary", function()
    local mins = math.floor((os.clock()-startedAt)/60)
    notify("Session Summary", mins .. " minutes • " .. #Players:GetPlayers() .. " players")
end)
updateSession()

-- SETTINGS
local settings = pages.Settings
label(settings, "Appearance & Quick Controls")
button(settings, "Scale +", function()
    uiScale = math.clamp(uiScale + 0.05, 0.75, 1.2); scale.Scale = uiScale
    log("UI scale " .. string.format("%.2f", uiScale))
end)
button(settings, "Scale -", function()
    uiScale = math.clamp(uiScale - 0.05, 0.75, 1.2); scale.Scale = uiScale
    log("UI scale " .. string.format("%.2f", uiScale))
end)
button(settings, "Theme: Violet", function()
    currentTheme = "Violet"; accent = Color3.fromRGB(160,105,255)
    notify("Theme", "Violet theme selected")
end)
button(settings, "Theme: Cyan", function()
    currentTheme = "Cyan"; accent = Color3.fromRGB(70,205,230)
    notify("Theme", "Cyan theme selected")
end)
button(settings, "Floating Button: Toggle", function()
    reopen.Visible = not reopen.Visible
    notify("Floating Button", reopen.Visible and "Enabled" or "Hidden")
end)
button(settings, "Notification Test", function() notify("VERON HUB", "Everything is running smoothly.") end)

-- COMPAT
local compat = pages.Compat
label(compat, "Compatibility Check")
local compatText = info(compat, "Run a basic environment check.", 100)
button(compat, "Run Compatibility Check", function()
    local hasTouch = UIS.TouchEnabled
    local hasKeyboard = UIS.KeyboardEnabled
    local hasGetHui = typeof(gethui) == "function"
    local hasClipboard = typeof(setclipboard) == "function"
    compatText.Text = "Touch: " .. tostring(hasTouch) ..
        "\nKeyboard: " .. tostring(hasKeyboard) ..
        "\ngethui: " .. tostring(hasGetHui) ..
        "\nClipboard: " .. tostring(hasClipboard) ..
        "\nUI parent: " .. gui.Parent.Name
    log("Compatibility check completed")
end)
info(compat, "Compatibility results are best-effort. Executor APIs differ and may change.", 42)

-- LOGS
local logPage = pages.Logs
label(logPage, "Activity Logs")
local logBox = make("TextLabel", {
    Size=UDim2.new(1,0,0,220), BackgroundColor3=Color3.fromRGB(27,25,38),
    Text="No logs yet", TextColor3=Color3.fromRGB(205,198,220),
    Font=Enum.Font.Code, TextSize=10, TextWrapped=true,
    TextXAlignment=Enum.TextXAlignment.Left, TextYAlignment=Enum.TextYAlignment.Top,
    BorderSizePixel=0
}, logPage)
corner(logBox, 8)
button(logPage, "Refresh Logs", function()
    logBox.Text = table.concat(logs, "\n")
end)
button(logPage, "Clear Logs", function()
    table.clear(logs); logBox.Text = "Logs cleared"
end)

-- Camera follow: local camera-only feature, not character movement.
local followButton = button(playerPage, "Follow Selected Player (Camera)", function()
    if not selectedPlayer then notify("Follow", "Select a player first"); return end
    following = not following
    if not following then
        workspace.CurrentCamera.CameraSubject = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
        notify("Follow", "Camera follow stopped")
    else
        local hum = selectedPlayer.Character and selectedPlayer.Character:FindFirstChildOfClass("Humanoid")
        if hum then
            workspace.CurrentCamera.CameraSubject = hum
            notify("Follow", "Camera following @" .. selectedPlayer.Name)
        else
            following = false
            notify("Follow", "Player character unavailable")
        end
    end
end)

RunService.RenderStepped:Connect(function()
    if gui.Parent == nil then return end
    if logBox and logBox.Parent and pages.Logs.Visible then
        logBox.Text = table.concat(logs, "\n")
    end
end)

showPage("Home")
log("VERON HUB v" .. VERSION .. " loaded")
notify("VERON HUB v" .. VERSION, "Ultimate Edition loaded")
