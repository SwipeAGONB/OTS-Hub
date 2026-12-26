local Rayfield = loadstring(game:HttpGet('https://sirius.menu/rayfield'))()
local UserInputService = game:GetService("UserInputService")
local RunService        = game:GetService("RunService")
local VirtualUser       = game:GetService("VirtualUser")
local Players           = game:GetService("Players")
local Lighting          = game:GetService("Lighting")
local TeleportService   = game:GetService("TeleportService")
local CoreGui           = game:GetService("CoreGui")
local HttpService       = game:GetService("HttpService")
local StarterGui        = game:GetService("StarterGui")
local TweenService      = game:GetService("TweenService")
local Workspace         = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local Mouse       = LocalPlayer:GetMouse()
local Camera      = Workspace.CurrentCamera

local state = {
    walkSpeed = 16, defaultWalkSpeed = 16, enforceWalkSpeed = true,
    sprintEnabled = true, sprintMultiplier = 2.0, isSprinting = false,
    jumpPower = 50, defaultJumpPower = 50, enforceJumpPower = true,
    infiniteJump = false, autoJump = false, bhop = false,
    wallWalk = false, sitToggle = false,

    clickTp = false, antiVoid = false, antiFling = false, antiTp = false,
    selectedPlayer = nil, spectating = false, loopTp = false,
    bringPlayer = false, attachPlayer = false, spinPlayer = false,

    freecam = false, freecamSpeed = 60, freecamSensitivity = 0.25,
    esp = false, espShowDetails = true, espTeamCheck = false,
    espBox = false, espTracer = false, espChams = false,
    espColor = Color3.fromRGB(220, 20, 60),
    fullbright = false, noFog = false, noBloom = false,
    removeGrass = false, removeDecals = false, removeParticles = false,
    crosshair = false, watermark = true, fovCircle = false, fovRadius = 120,

    gravity = 196, timeOfDay = 14, fov = 70,
    graphicsQuality = 10, fpsCap = 240,

    fly = false, float = false, flySpeed = 50,

    antiAfk = true, noclip = false, chatSpam = false, chatMessage = "OTS on top!",
    chatDelay = 3, autoRejoin = false, autoClick = false,

    noRecoil = false, noRecoilStrength = 100, noRecoilSmoothing = 1.0,
    pullDownMacro = false, pullDownStrength = 12, pullDownDelay = 0.03,
    noSpread = false, noGunBob = false,

    waypoints = {}, selectedWaypoint = nil, newWaypointName = "",

    accent = Color3.fromRGB(220, 20, 60),
    uiTransparency = 0.05,
}

local originalLighting = {
    Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
    GlobalShadows = Lighting.GlobalShadows, FogEnd = Lighting.FogEnd,
    FogStart = Lighting.FogStart, Brightness = Lighting.Brightness,
    ClockTime = Lighting.ClockTime, ExposureCompensation = Lighting.ExposureCompensation,
}

local espObjects   = {}
local savedCanCollide = {}
local lastSafeCFrame  = nil
local keys = { W=false, A=false, S=false, D=false, E=false, Q=false }
local originalEffects = {}
local originalDecals  = {}
local originalGrass   = nil
local connections     = {}

local freecamCFrame = CFrame.identity
local yaw, pitch = 0, 0
local savedCameraType = nil
local savedAnchoredState = false

local savedRecoil = {}   -- [Instance] = {property = value}
local recoilConnections = {}
local camRecoilConn = nil

local function notify(title, content, duration)
    Rayfield:Notify({ Title = title, Content = content, Duration = duration or 4 })
end

local function getCharacterParts()
    local char = LocalPlayer.Character
    if not char then return nil, nil, nil end
    return char,
        char:FindFirstChildOfClass("Humanoid"),
        char:FindFirstChild("HumanoidRootPart")
end

local function safe(fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then warn("[OTS] " .. tostring(err)) end
    end
end

local function clearMovementInstances(hrp)
    if not hrp then return end
    for _, name in ipairs({ "FlyBV", "FlyBG", "FloatBV", "SpinBAV", "AntiFlingBV" }) do
        local obj = hrp:FindFirstChild(name)
        if obj then obj:Destroy() end
    end
end

local function setKey(kc, isDown)
    if kc == Enum.KeyCode.W then keys.W = isDown
    elseif kc == Enum.KeyCode.S then keys.S = isDown
    elseif kc == Enum.KeyCode.A then keys.A = isDown
    elseif kc == Enum.KeyCode.D then keys.D = isDown
    elseif kc == Enum.KeyCode.E then keys.E = isDown
    elseif kc == Enum.KeyCode.Q then keys.Q = isDown
    elseif kc == Enum.KeyCode.LeftShift then state.isSprinting = isDown end
end

local function applyNoclip(char, enabled)
    if not char then return end
    if enabled then
        for _, part in ipairs(char:GetDescendants()) do
            if part:IsA("BasePart") then
                if savedCanCollide[part] == nil then savedCanCollide[part] = part.CanCollide end
                if part.CanCollide then part.CanCollide = false end
            end
        end
    else
        for part, was in pairs(savedCanCollide) do
            if part and part.Parent then part.CanCollide = was end
        end
        table.clear(savedCanCollide)
    end
end

local function restoreCamera()
    local cam = Workspace.CurrentCamera
    local _, humanoid = getCharacterParts()
    if cam then
        cam.CameraType = Enum.CameraType.Custom
        if humanoid then cam.CameraSubject = humanoid end
    end
end

local function setFreecam(enabled)
    local cam = Workspace.CurrentCamera
    local _, humanoid, hrp = getCharacterParts()
    if not cam then return end
    state.freecam = enabled
    if enabled then
        savedCameraType = cam.CameraType
        cam.CameraType = Enum.CameraType.Scriptable
        cam.CameraSubject = nil
        freecamCFrame = cam.CFrame
        local _, ry, rx = cam.CFrame:ToOrientation()
        yaw, pitch = ry, rx
        if hrp then
            savedAnchoredState = hrp.Anchored
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.Anchored = true
        end
        if humanoid then humanoid.PlatformStand = true end
        UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
    else
        if hrp then hrp.Anchored = savedAnchoredState end
        if humanoid then humanoid.PlatformStand = false end
        UserInputService.MouseBehavior = Enum.MouseBehavior.Default
        cam.CameraType = savedCameraType or Enum.CameraType.Custom
        restoreCamera()
    end
end

local function applyFullbright(enabled)
    if enabled then
        Lighting.Ambient = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
        Lighting.GlobalShadows = false
        Lighting.Brightness = 3
        Lighting.ExposureCompensation = 0.4
        Lighting.FogEnd = 1e6
        Lighting.FogStart = 1e6
    else
        Lighting.Ambient = originalLighting.Ambient
        Lighting.OutdoorAmbient = originalLighting.OutdoorAmbient
        Lighting.GlobalShadows = originalLighting.GlobalShadows
        Lighting.Brightness = originalLighting.Brightness
        Lighting.ExposureCompensation = originalLighting.ExposureCompensation
        Lighting.FogEnd = originalLighting.FogEnd
        Lighting.FogStart = originalLighting.FogStart
    end
end

local function applyNoFog(enabled)
    if enabled then
        Lighting.FogEnd = 1e6
        Lighting.FogStart = 1e6
    else
        Lighting.FogEnd = originalLighting.FogEnd
        Lighting.FogStart = originalLighting.FogStart
    end
end

local function applyNoBloom(enabled)
    if enabled then
        for _, e in ipairs(Lighting:GetChildren()) do
            if e:IsA("BloomEffect") or e:IsA("BlurEffect") or e:IsA("SunRaysEffect")
                or e:IsA("DepthOfFieldEffect") or e:IsA("ColorCorrectionEffect") then
                if not originalEffects[e] then
                    originalEffects[e] = { enabled = e.Enabled, parent = e.Parent }
                end
                e.Enabled = false
            end
        end
    else
        for e, data in pairs(originalEffects) do
            if e and e.Parent and e:IsA("PostEffect") then e.Enabled = data.enabled end
        end
    end
end

local function applyRemoveDecals(enabled)
    if enabled then
        for _, d in ipairs(Workspace:GetDescendants()) do
            if d:IsA("Decal") or d:IsA("Texture") then
                if originalDecals[d] == nil then originalDecals[d] = d.Transparency end
                d.Transparency = 1
            end
        end
    else
        for d, t in pairs(originalDecals) do
            if d and d.Parent then d.Transparency = t end
        end
        table.clear(originalDecals)
    end
end

local function applyRemoveParticles(enabled)
    if enabled then
        for _, d in ipairs(Workspace:GetDescendants()) do
            if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke")
                or d:IsA("Fire") or d:IsA("Sparkles") then
                if originalEffects[d] == nil then originalEffects[d] = { enabled = d.Enabled, parent = d.Parent } end
                d.Enabled = false
            end
        end
    else
        for e, data in pairs(originalEffects) do
            if e and e.Parent and (e:IsA("ParticleEmitter") or e:IsA("Trail") or e:IsA("Smoke") or e:IsA("Fire") or e:IsA("Sparkles")) then
                e.Enabled = data.enabled
            end
        end
    end
end

local function applyRemoveGrass(enabled)
    local terrain = Workspace:FindFirstChildOfClass("Terrain")
    if not terrain then return end
    if enabled then
        originalGrass = terrain.Decoration
        terrain.Decoration = false
    elseif originalGrass ~= nil then
        terrain.Decoration = originalGrass
    end
end

local function removePlayerEsp(player)
    local data = espObjects[player]
    if data then
        for _, obj in pairs(data) do
            if typeof(obj) == "Instance" and obj.Parent then obj:Destroy() end
        end
        espObjects[player] = nil
    end
end

local function clearAllEsp()
    for player in pairs(espObjects) do removePlayerEsp(player) end
end

local function createEsp(player, pChar, pHrp)
    local highlight = Instance.new("Highlight")
    highlight.FillColor = state.espColor
    highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
    highlight.FillTransparency = 0.45
    highlight.OutlineTransparency = 0
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.Enabled = state.esp
    highlight.Parent = pChar

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "OTS_ESP_Tag"
    billboard.Size = UDim2.new(0, 200, 0, 44)
    billboard.StudsOffset = Vector3.new(0, 3.5, 0)
    billboard.AlwaysOnTop = true
    billboard.Enabled = state.espShowDetails
    billboard.Adornee = pHrp
    billboard.Parent = pChar

    local label = Instance.new("TextLabel")
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.Font = Enum.Font.GothamBold
    label.TextSize = 13
    label.TextColor3 = state.espColor
    label.TextStrokeTransparency = 0.2
    label.Parent = billboard

    local box = Instance.new("BillboardGui")
    box.Name = "OTS_ESP_Box"
    box.Size = UDim2.new(0, 60, 0, 90)
    box.AlwaysOnTop = true
    box.Adornee = pHrp
    box.Enabled = state.espBox
    box.Parent = pChar
    local boxFrame = Instance.new("Frame")
    boxFrame.Size = UDim2.fromScale(1, 1)
    boxFrame.BackgroundTransparency = 1
    boxFrame.Parent = box
    local boxStroke = Instance.new("UIStroke")
    boxStroke.Color = state.espColor
    boxStroke.Thickness = 1.5
    boxStroke.Parent = boxFrame

    local tracerHolder = CoreGui:FindFirstChild("OTS_Overlay")
    if not tracerHolder then
        tracerHolder = Instance.new("ScreenGui")
        tracerHolder.Name = "OTS_Overlay"
        tracerHolder.IgnoreGuiInset = true
        tracerHolder.ResetOnSpawn = false
        tracerHolder.Parent = CoreGui
    end
    local tracer = Instance.new("Frame")
    tracer.Name = "OTS_Tracer"
    tracer.BackgroundColor3 = state.espColor
    tracer.BorderSizePixel = 0
    tracer.Size = UDim2.new(0, 2, 0, 0)
    tracer.AnchorPoint = Vector2.new(0.5, 1)
    tracer.Visible = state.espTracer
    tracer.ZIndex = 2
    tracer.Parent = tracerHolder

    return {
        highlight = highlight, billboard = billboard, label = label,
        box = box, boxFrame = boxFrame, boxStroke = boxStroke, tracer = tracer,
    }
end

local overlay = CoreGui:FindFirstChild("OTS_Overlay")
if not overlay then
    overlay = Instance.new("ScreenGui")
    overlay.Name = "OTS_Overlay"
    overlay.IgnoreGuiInset = true
    overlay.ResetOnSpawn = false
    overlay.DisplayOrder = 999
    overlay.Parent = CoreGui
end

local crosshairGui = Instance.new("Frame")
crosshairGui.Name = "OTS_Crosshair"
crosshairGui.AnchorPoint = Vector2.new(0.5, 0.5)
crosshairGui.Position = UDim2.fromScale(0.5, 0.5)
crosshairGui.Size = UDim2.fromOffset(20, 20)
crosshairGui.BackgroundTransparency = 1
crosshairGui.Visible = false
crosshairGui.Parent = overlay
local chH = Instance.new("Frame")
chH.BackgroundColor3 = Color3.fromRGB(255, 255, 255); chH.BorderSizePixel = 0
chH.AnchorPoint = Vector2.new(0.5, 0.5); chH.Position = UDim2.fromScale(0.5, 0.5)
chH.Size = UDim2.new(1, 0, 0, 2); chH.Parent = crosshairGui
local chV = chH:Clone(); chV.Size = UDim2.new(0, 2, 1, 0); chV.Parent = crosshairGui

local watermark = Instance.new("TextLabel")
watermark.Name = "OTS_Watermark"
watermark.AnchorPoint = Vector2.new(1, 0)
watermark.Position = UDim2.new(1, -12, 0, 12)
watermark.Size = UDim2.fromOffset(300, 26)
watermark.BackgroundColor3 = Color3.fromRGB(12, 12, 15)
watermark.BackgroundTransparency = 0.15
watermark.BorderSizePixel = 0
watermark.Font = Enum.Font.GothamBold
watermark.TextSize = 14
watermark.TextColor3 = Color3.fromRGB(255, 255, 255)
watermark.TextXAlignment = Enum.TextXAlignment.Right
watermark.Text = "OTS Hub | FPS: --"
watermark.Visible = true
watermark.Parent = overlay

local fovCircle = Instance.new("Frame")
fovCircle.Name = "OTS_FOV"
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.Position = UDim2.fromScale(0.5, 0.5)
fovCircle.BackgroundTransparency = 1
fovCircle.Visible = false
fovCircle.Parent = overlay
local fovStroke = Instance.new("UIStroke")
fovStroke.Color = state.accent
fovStroke.Thickness = 1.5
fovStroke.Transparency = 0.3
fovStroke.Parent = fovCircle

UserInputService.InputBegan:Connect(function(input, gp)
    if gp then return end
    setKey(input.KeyCode, true)

    if state.clickTp and input.UserInputType == Enum.UserInputType.MouseButton1
        and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) then
        local _, _, hrp = getCharacterParts()
        if hrp and Mouse.Target and Mouse.Hit then
            hrp.CFrame = CFrame.new(Mouse.Hit.Position + Vector3.new(0, 3, 0))
        end
    end
end)

UserInputService.InputEnded:Connect(function(input) setKey(input.KeyCode, false) end)

UserInputService.InputChanged:Connect(function(input)
    if state.freecam and input.UserInputType == Enum.UserInputType.MouseMovement then
        yaw   -= input.Delta.X * state.freecamSensitivity * 0.017
        pitch  = math.clamp(pitch - input.Delta.Y * state.freecamSensitivity * 0.017, -math.rad(85), math.rad(85))
    end
end)

UserInputService.JumpRequest:Connect(function()
    if state.infiniteJump then
        local _, humanoid = getCharacterParts()
        if humanoid then humanoid:ChangeState(Enum.HumanoidStateType.Jumping) end
    end
end)

LocalPlayer.Idled:Connect(function()
    if not state.antiAfk then return end
    VirtualUser:Button2Down(Vector2.new(0, 0), Workspace.CurrentCamera.CFrame)
    task.wait(1)
    VirtualUser:Button2Up(Vector2.new(0, 0), Workspace.CurrentCamera.CFrame)
end)

local Window = Rayfield:CreateWindow({
    Name = "OTS!!! 🟣",
    LoadingTitle = "Made by Millie & Crispy (OTS Team)",
    LoadingSubtitle = "v6.0 — Crimson Reborn",
    ConfigurationSaving = { Enabled = true, FolderName = "MillieHub", FileName = "GunSim" },
    KeySystem = true,
    KeySettings = {
        Title = "MILLIE AND CRISPY LIL DIDDY PARTY",
        Subtitle = "Link In Discord Server",
        Note = "Join Server From Misc Tab",
        FileName = "MillieHubKey",
        SaveKey = true,
        GrabKeyFromSite = true,
        Key = "4NemGrave",
    },
})

local function applyTheme(accent)
    state.accent = accent
    task.spawn(function()
        task.wait(0.35)
        local targets = { CoreGui, LocalPlayer:FindFirstChildOfClass("PlayerGui") }
        for _, parent in ipairs(targets) do
            if parent then
                for _, gui in ipairs(parent:GetChildren()) do
                    if gui:IsA("ScreenGui") and (string.find(string.lower(gui.Name), "rayfield") or gui:FindFirstChild("Main", true)) then
                        local main = gui:FindFirstChild("Main", true)
                        if main and main:IsA("Frame") then
                            main.BackgroundColor3 = Color3.fromRGB(10, 10, 13)
                            main.BorderSizePixel = 0
                            local stroke = main:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke")
                            stroke.Color = accent
                            stroke.Thickness = 1.6
                            stroke.Parent = main
                            local grad = main:FindFirstChild("OTS_Grad") or Instance.new("UIGradient")
                            grad.Name = "OTS_Grad"
                            grad.Rotation = 135
                            grad.Color = ColorSequence.new({
                                ColorSequenceKeypoint.new(0.0, Color3.fromRGB(40, 6, 14)),
                                ColorSequenceKeypoint.new(0.5, Color3.fromRGB(12, 12, 16)),
                                ColorSequenceKeypoint.new(1.0, Color3.fromRGB(24, 24, 30)),
                            })
                            grad.Parent = main
                        end
                        for _, d in ipairs(gui:GetDescendants()) do
                            if d:IsA("TextLabel") or d:IsA("TextButton") then
                                if string.find(d.Text, "OTS") then d.TextColor3 = Color3.fromRGB(255, 255, 255) end
                            elseif d:IsA("Frame") and d.BackgroundColor3 == Color3.fromRGB(255, 255, 255) then
                                d.BackgroundColor3 = accent
                            end
                        end
                    end
                end
            end
        end
    end)
end
applyTheme(state.accent)

local MovementTab  = Window:CreateTab("Movement",  4483362458)   -- run
local VisualsTab   = Window:CreateTab("Visuals",   4483362458)   -- eye
local WorldTab     = Window:CreateTab("World",     4483362458)   -- globe
local CombatTab    = Window:CreateTab("Combat",    4483362458)   -- sword
local RecoilTab    = Window:CreateTab("No Recoil", 4483362458)   -- crosshair
local WaypointsTab = Window:CreateTab("Waypoints", 4483362458)   -- pin
local HubTab       = Window:CreateTab("Script Hub",4483362458)   -- hub
local MiscTab      = Window:CreateTab("Misc",      4483362458)   -- wrench
local UITab        = Window:CreateTab("UI",        4483362458)   -- palette

MovementTab:CreateSection("Speed")

local walkSpeedSlider = MovementTab:CreateSlider({
    Name = "Walk Speed", Range = {0, 300}, Increment = 1, Suffix = "Speed",
    CurrentValue = 16, Flag = "WalkSpeedSlider",
    Callback = function(v) state.walkSpeed = v end,
})

MovementTab:CreateToggle({
    Name = "Enforce Custom WalkSpeed", CurrentValue = true, Flag = "EnforceWalkSpeedToggle",
    Callback = function(v) state.enforceWalkSpeed = v end,
})

MovementTab:CreateButton({
    Name = "Reset WalkSpeed to Game Default",
    Callback = function()
        state.walkSpeed = state.defaultWalkSpeed
        walkSpeedSlider:Set(state.defaultWalkSpeed)
        local _, h = getCharacterParts()
        if h then h.WalkSpeed = state.defaultWalkSpeed end
        notify("Movement", "WalkSpeed reset to " .. state.defaultWalkSpeed)
    end,
})

MovementTab:CreateToggle({
    Name = "Sprint Multiplier (Hold LeftShift)", CurrentValue = true, Flag = "SprintToggle",
    Callback = function(v) state.sprintEnabled = v end,
})

MovementTab:CreateSlider({
    Name = "Sprint Multiplier", Range = {1.1, 5.0}, Increment = 0.1, Suffix = "x",
    CurrentValue = 2.0, Flag = "SprintMultiplierSlider",
    Callback = function(v) state.sprintMultiplier = v end,
})

MovementTab:CreateSection("Jump")

local jumpSlider = MovementTab:CreateSlider({
    Name = "Jump Power", Range = {0, 300}, Increment = 1, Suffix = "Power",
    CurrentValue = 50, Flag = "JumpSlider",
    Callback = function(v) state.jumpPower = v end,
})

MovementTab:CreateToggle({
    Name = "Enforce Custom JumpPower", CurrentValue = true, Flag = "EnforceJumpPowerToggle",
    Callback = function(v) state.enforceJumpPower = v end,
})

MovementTab:CreateButton({
    Name = "Reset JumpPower to Game Default",
    Callback = function()
        state.jumpPower = state.defaultJumpPower
        jumpSlider:Set(state.defaultJumpPower)
        local _, h = getCharacterParts()
        if h then h.UseJumpPower = true; h.JumpPower = state.defaultJumpPower end
        notify("Movement", "JumpPower reset to " .. state.defaultJumpPower)
    end,
})

MovementTab:CreateToggle({
    Name = "Infinite Jump", CurrentValue = false, Flag = "InfJump",
    Callback = function(v) state.infiniteJump = v end,
})

MovementTab:CreateToggle({
    Name = "Auto Jump (Hold Space)", CurrentValue = false, Flag = "AutoJump",
    Callback = function(v) state.autoJump = v end,
})

MovementTab:CreateToggle({
    Name = "Bunny Hop (Auto-Jump on Ground)", CurrentValue = false, Flag = "BHop",
    Callback = function(v) state.bhop = v end,
})

MovementTab:CreateSection("Flight")

MovementTab:CreateToggle({
    Name = "Fly (WASD + E/Q)", CurrentValue = false, Flag = "FlyToggle",
    Callback = function(v) state.fly = v; if v then state.float = false end end,
})

MovementTab:CreateToggle({
    Name = "Float (E/Q Elevate)", CurrentValue = false, Flag = "FloatToggle",
    Callback = function(v) state.float = v; if v then state.fly = false end end,
})

MovementTab:CreateSlider({
    Name = "Fly / Float Speed", Range = {10, 500}, Increment = 1, Suffix = "Speed",
    CurrentValue = 50, Flag = "FlySpeedSlider",
    Callback = function(v) state.flySpeed = v end,
})

MovementTab:CreateToggle({
    Name = "Wall Walk", CurrentValue = false, Flag = "WallWalk",
    Callback = function(v) state.wallWalk = v end,
})

MovementTab:CreateSection("Character")

MovementTab:CreateToggle({
    Name = "Sit / Unsit", CurrentValue = false, Flag = "SitToggle",
    Callback = function(v)
        state.sitToggle = v
        local _, h = getCharacterParts()
        if h then h.Sit = v end
    end,
})

VisualsTab:CreateSection("Camera")

VisualsTab:CreateToggle({
    Name = "Freecam (WASD + E/Q + Mouse)", CurrentValue = false, Flag = "FreecamToggle",
    Callback = function(v) setFreecam(v) end,
})

VisualsTab:CreateSlider({
    Name = "Freecam Speed", Range = {10, 250}, Increment = 5, Suffix = "Speed",
    CurrentValue = 60, Flag = "FreecamSpeedSlider",
    Callback = function(v) state.freecamSpeed = v end,
})

VisualsTab:CreateSlider({
    Name = "Freecam Sensitivity", Range = {0.05, 1.0}, Increment = 0.05, Suffix = "x",
    CurrentValue = 0.25, Flag = "FreecamSensSlider",
    Callback = function(v) state.freecamSensitivity = v end,
})

VisualsTab:CreateSection("Player ESP")

VisualsTab:CreateToggle({
    Name = "Player ESP (Highlight)", CurrentValue = false, Flag = "PlayerESP",
    Callback = function(v) state.esp = v; if not v then clearAllEsp() end end,
})

VisualsTab:CreateToggle({
    Name = "ESP Box", CurrentValue = false, Flag = "ESPBox",
    Callback = function(v)
        state.espBox = v
        for _, d in pairs(espObjects) do if d.box then d.box.Enabled = v end end
    end,
})

VisualsTab:CreateToggle({
    Name = "ESP Tracer", CurrentValue = false, Flag = "ESPTracer",
    Callback = function(v)
        state.espTracer = v
        for _, d in pairs(espObjects) do if d.tracer then d.tracer.Visible = v end end
    end,
})

VisualsTab:CreateToggle({
    Name = "ESP Name, Health & Distance", CurrentValue = true, Flag = "ESPDetailsToggle",
    Callback = function(v)
        state.espShowDetails = v
        for _, d in pairs(espObjects) do if d.billboard then d.billboard.Enabled = v end end
    end,
})

VisualsTab:CreateToggle({
    Name = "ESP Team Check (Hide Teammates)", CurrentValue = false, Flag = "ESPTeamCheck",
    Callback = function(v) state.espTeamCheck = v end,
})

VisualsTab:CreateColorPicker({
    Name = "ESP Color", Color = state.espColor, Flag = "ESPColorPicker",
    Callback = function(v)
        state.espColor = v
        for _, d in pairs(espObjects) do
            if d.highlight then d.highlight.FillColor = v end
            if d.label then d.label.TextColor3 = v end
            if d.boxStroke then d.boxStroke.Color = v end
            if d.tracer then d.tracer.BackgroundColor3 = v end
        end
    end,
})

VisualsTab:CreateSection("Lighting")

VisualsTab:CreateToggle({
    Name = "Fullbright", CurrentValue = false, Flag = "FullbrightToggle",
    Callback = function(v) state.fullbright = v; applyFullbright(v) end,
})

VisualsTab:CreateToggle({
    Name = "No Fog", CurrentValue = false, Flag = "NoFogToggle",
    Callback = function(v) state.noFog = v; applyNoFog(v) end,
})

VisualsTab:CreateToggle({
    Name = "No Bloom / Blur / DOF", CurrentValue = false, Flag = "NoBloomToggle",
    Callback = function(v) state.noBloom = v; applyNoBloom(v) end,
})

VisualsTab:CreateSection("World Cleanup")

VisualsTab:CreateToggle({
    Name = "Remove Grass", CurrentValue = false, Flag = "RemoveGrass",
    Callback = function(v) state.removeGrass = v; applyRemoveGrass(v) end,
})

VisualsTab:CreateToggle({
    Name = "Remove Decals / Textures", CurrentValue = false, Flag = "RemoveDecals",
    Callback = function(v) state.removeDecals = v; applyRemoveDecals(v) end,
})

VisualsTab:CreateToggle({
    Name = "Remove Particles / Trails", CurrentValue = false, Flag = "RemoveParticles",
    Callback = function(v) state.removeParticles = v; applyRemoveParticles(v) end,
})

WorldTab:CreateSection("Environment")

WorldTab:CreateSlider({
    Name = "Gravity", Range = {0, 200}, Increment = 1, Suffix = "Grav",
    CurrentValue = 196, Flag = "GravitySlider",
    Callback = function(v) state.gravity = v; Workspace.Gravity = v end,
})

WorldTab:CreateButton({ Name = "Gravity: Earth (196)", Callback = function() Workspace.Gravity = 196; notify("World", "Gravity set to Earth") end })
WorldTab:CreateButton({ Name = "Gravity: Moon (32)",  Callback = function() Workspace.Gravity = 32;  notify("World", "Gravity set to Moon") end })
WorldTab:CreateButton({ Name = "Gravity: Zero-G (0)", Callback = function() Workspace.Gravity = 0;   notify("World", "Gravity set to Zero-G") end })

WorldTab:CreateSlider({
    Name = "Time of Day", Range = {0, 24}, Increment = 0.1, Suffix = "Hours",
    CurrentValue = 14, Flag = "TimeSlider",
    Callback = function(v) state.timeOfDay = v; Lighting.ClockTime = v end,
})

WorldTab:CreateSection("Camera")

WorldTab:CreateSlider({
    Name = "Field of View (FOV)", Range = {40, 160}, Increment = 1, Suffix = "FOV",
    CurrentValue = 70, Flag = "FOVSlider",
    Callback = function(v)
        state.fov = v
        local cam = Workspace.CurrentCamera
        if cam then cam.FieldOfView = v end
    end,
})

WorldTab:CreateSection("Performance")

WorldTab:CreateSlider({
    Name = "Graphics Quality", Range = {1, 21}, Increment = 1, Suffix = "Lvl",
    CurrentValue = 10, Flag = "GraphicsSlider",
    Callback = function(v)
        state.graphicsQuality = v
        pcall(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel["Level" .. math.clamp(v, 1, 10)]
        end)
    end,
})

WorldTab:CreateSlider({
    Name = "FPS Cap", Range = {30, 360}, Increment = 10, Suffix = "FPS",
    CurrentValue = 240, Flag = "FPSCapSlider",
    Callback = function(v)
        state.fpsCap = v
        pcall(function() setfpscap(v) end)
    end,
})

WorldTab:CreateButton({
    Name = "Unlock FPS (9999)", Callback = function() pcall(function() setfpscap(9999) end); notify("World", "FPS unlocked") end,
})

WorldTab:CreateSection("Server")

WorldTab:CreateButton({
    Name = "Rejoin Server",
    Callback = function() TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LocalPlayer) end,
})

WorldTab:CreateButton({
    Name = "Server Hop",
    Callback = function()
        notify("World", "Fetching servers...")
        task.spawn(function()
            local ok, res = pcall(function()
                return HttpService:JSONDecode(game:HttpGetAsync(
                    "https://games.roblox.com/v1/games/" .. game.PlaceId .. "/servers/Public?sortOrder=Asc&limit=100"))
            end)
            if ok and res and res.data then
                local list = {}
                for _, s in ipairs(res.data) do
                    if s.id ~= game.JobId and s.playing < s.maxPlayers then table.insert(list, s.id) end
                end
                if #list > 0 then
                    TeleportService:TeleportToPlaceInstance(game.PlaceId, list[math.random(1, #list)], LocalPlayer)
                else
                    notify("World", "No available servers found")
                end
            else
                notify("World", "Server hop failed")
            end
        end)
    end,
})

CombatTab:CreateSection("Targeting")

local playerDropdown = CombatTab:CreateDropdown({
    Name = "Select Target Player",
    Options = (function()
        local t = {}
        for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer then table.insert(t, p.Name) end end
        if #t == 0 then t = {"None"} end
        return t
    end)(),
    CurrentOption = { "None" }, MultipleOptions = false, Flag = "TargetPlayerDropdown",
    Callback = function(o) state.selectedPlayer = typeof(o) == "table" and o[1] or o end,
})

local function refreshPlayerDropdown()
    local list = {}
    for _, p in ipairs(Players:GetPlayers()) do if p ~= LocalPlayer then table.insert(list, p.Name) end end
    if #list == 0 then list = {"None"} end
    playerDropdown:Refresh(list, true)
    if state.selectedPlayer and not table.find(list, state.selectedPlayer) then
        state.selectedPlayer = list[1] ~= "None" and list[1] or nil
    end
end

CombatTab:CreateButton({ Name = "Refresh Player List", Callback = refreshPlayerDropdown })

CombatTab:CreateButton({
    Name = "Teleport to Selected Player",
    Callback = function()
        local target = Players:FindFirstChild(state.selectedPlayer or "")
        local _, _, myHrp = getCharacterParts()
        local tHrp = target and target.Character and target.Character:FindFirstChild("HumanoidRootPart")
        if myHrp and tHrp then
            myHrp.CFrame = tHrp.CFrame + Vector3.new(0, 3, 0)
            notify("Combat", "Teleported to " .. target.Name)
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Spectate Selected Player", CurrentValue = false, Flag = "SpectatePlayerToggle",
    Callback = function(v)
        state.spectating = v
        if not v and not state.freecam then restoreCamera() end
    end,
})

CombatTab:CreateToggle({
    Name = "Loop Teleport to Selected Player", CurrentValue = false, Flag = "LoopTpToggle",
    Callback = function(v) state.loopTp = v end,
})

CombatTab:CreateToggle({
    Name = "Attach to Selected Player", CurrentValue = false, Flag = "AttachToggle",
    Callback = function(v)
        state.attachPlayer = v
        local _, _, hrp = getCharacterParts()
        if not v and hrp then
            local w = hrp:FindFirstChild("OTS_AttachWeld")
            if w then w:Destroy() end
        end
    end,
})

CombatTab:CreateToggle({
    Name = "Spin Selected Player (visual)", CurrentValue = false, Flag = "SpinToggle",
    Callback = function(v) state.spinPlayer = v end,
})

CombatTab:CreateSection("Action")

CombatTab:CreateToggle({
    Name = "Ctrl + Click Teleport", CurrentValue = false, Flag = "ClickTpToggle",
    Callback = function(v) state.clickTp = v end,
})

CombatTab:CreateButton({
    Name = "Kill Local Character",
    Callback = function()
        local _, h = getCharacterParts()
        if h then h.Health = 0 end
    end,
})

CombatTab:CreateToggle({
    Name = "Auto Click (Tool)", CurrentValue = false, Flag = "AutoClick",
    Callback = function(v)
        state.autoClick = v
        if v then
            task.spawn(function()
                while state.autoClick do
                    local tool = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Tool")
                    if tool then pcall(function() tool:Activate() end) end
                    task.wait(0.1)
                end
            end)
        end
    end,
})

RecoilTab:CreateSection("Recoil Control")

RecoilTab:CreateToggle({
    Name = "No Recoil (Camera)", CurrentValue = false, Flag = "NoRecoilToggle",
    Callback = function(v)
        state.noRecoil = v
        if v then
            if camRecoilConn then camRecoilConn:Disconnect() end
            camRecoilConn = RunService.RenderStepped:Connect(function()
                if not state.noRecoil then return end
                local cam = Workspace.CurrentCamera
                if cam and cam.CameraType ~= Enum.CameraType.Scriptable then
                    local rx, ry, rz = cam.CFrame:ToOrientation()
                    local locked = CFrame.new(cam.CFrame.Position) * CFrame.fromEulerAnglesYXZ(ry, rx, rz)
                    cam.CFrame = locked
                end
            end)
        else
            if camRecoilConn then camRecoilConn:Disconnect(); camRecoilConn = nil end
        end
    end,
})

RecoilTab:CreateSlider({
    Name = "No Recoil Strength", Range = {0, 100}, Increment = 1, Suffix = "%",
    CurrentValue = 100, Flag = "NoRecoilStrengthSlider",
    Callback = function(v) state.noRecoilStrength = v end,
})

RecoilTab:CreateSection("Pull-Down Macro")

RecoilTab:CreateToggle({
    Name = "Pull-Down Macro (Hold LMB)", CurrentValue = false, Flag = "PullDownToggle",
    Callback = function(v) state.pullDownMacro = v end,
})

RecoilTab:CreateSlider({
    Name = "Pull-Down Strength", Range = {1, 50}, Increment = 1, Suffix = "px",
    CurrentValue = 12, Flag = "PullDownStrengthSlider",
    Callback = function(v) state.pullDownStrength = v end,
})

RecoilTab:CreateSlider({
    Name = "Pull-Down Interval", Range = {0.005, 0.2}, Increment = 0.005, Suffix = "s",
    CurrentValue = 0.03, Flag = "PullDownDelaySlider",
    Callback = function(v) state.pullDownDelay = v end,
})

RecoilTab:CreateToggle({
    Name = "No Spread", CurrentValue = false, Flag = "NoSpreadToggle",
    Callback = function(v)
        state.noSpread = v
        if v then
            for _, tool in ipairs(LocalPlayer.Backpack:GetChildren()) do
                if tool:IsA("Tool") then
                    for _, d in ipairs(tool:GetDescendants()) do
                        if d:IsA("NumberValue") and (string.find(string.lower(d.Name), "spread")) then
                            if savedRecoil[d] == nil then savedRecoil[d] = d.Value end
                            d.Value = 0
                        end
                    end
                end
            end
        else
            for d, val in pairs(savedRecoil) do
                if d and d.Parent then d.Value = val end
            end
            table.clear(savedRecoil)
        end
    end,
})

RecoilTab:CreateToggle({
    Name = "No Gun Bob / Sway", CurrentValue = false, Flag = "NoGunBobToggle",
    Callback = function(v)
        state.noGunBob = v
        if v then
            for _, tool in ipairs(LocalPlayer.Backpack:GetChildren()) do
                if tool:IsA("Tool") then
                    for _, d in ipairs(tool:GetDescendants()) do
                        if d:IsA("NumberValue") and (string.find(string.lower(d.Name), "bob") or string.find(string.lower(d.Name), "sway")) then
                            if savedRecoil[d] == nil then savedRecoil[d] = d.Value end
                            d.Value = 0
                        end
                    end
                end
            end
        else
            for d, val in pairs(savedRecoil) do
                if d and d.Parent then d.Value = val end
            end
            table.clear(savedRecoil)
        end
    end,
})

RecoilTab:CreateSection("Siege Game Scripts")

local siegeScripts = {
    ["No Recoil / Trash ESP"] = "loadstring(game:HttpGet(\"https://cdn.luaprotect.dev/u/0b19cf/bOhYG8dxbnv5ng_w\"))()",
    ["Violence District (VD)"] = "loadstring(game:HttpGet(\"https://raw.githubusercontent.com/lixxWW/ViolenceDistrict/refs/heads/main/ViolenceDistrict.lua\"))()",
    ["Steal or Die"] = "loadstring(game:HttpGet(\"https://scriptblox.com/raw/Steal-Or-Die-UPDATE-best-script-232767\"))()",
    ["Piano Script"] = "loadstring(game:HttpGet(\"\\104\\116\\116\\112\\115\\58\\47\\47\\114\\97\\119\\46\\103\\105\\116\\104\\117\\98\\117\\115\\101\\114\\99\\111\\110\\116\\101\\110\\116\\46\\99\\111\\109\\47\\83\\99\\114\\105\\112\\116\\105\\110\\103\\45\\52\\48\\52\\47\\83\\99\\114\\105\\112\\116\\47\\114\\101\\102\\115\\47\\104\\101\\97\\100\\115\\47\\83\\99\\114\\105\\112\\116\\105\\110\\103\\45\\52\\48\\52\\45\\112\\97\\116\\99\\104\\45\\49\\47\\115\\99\\114\\105\\112\\116\\115\\47\\80\\105\\97\\110\\111\\46\\108\\117\\97\"))()",
}

for name, code in pairs(siegeScripts) do
    RecoilTab:CreateButton({
        Name = "Load: " .. name,
        Callback = function()
            notify("No Recoil", "Loading " .. name .. "...")
            task.spawn(function()
                local ok, err = pcall(function() loadstring(code)() end)
                if ok then notify("No Recoil", name .. " loaded") else notify("No Recoil", "Failed: " .. tostring(err)) end
            end)
        end,
    })
end

HubTab:CreateSection("External Scripts")

local hubScripts = {
    {
        name = "Violence District (VD)",
        url = "https://raw.githubusercontent.com/lixxWW/ViolenceDistrict/refs/heads/main/ViolenceDistrict.lua",
        loaded = false, env = nil,
    },
    {
        name = "No Recoil / Trash ESP",
        url = "https://cdn.luaprotect.dev/u/0b19cf/bOhYG8dxbnv5ng_w",
        loaded = false, env = nil,
    },
    {
        name = "Steal or Die",
        url = "https://scriptblox.com/raw/Steal-Or-Die-UPDATE-best-script-232767",
        loaded = false, env = nil,
    },
    {
        name = "Piano Script",
        url = "https://raw.githubusercontent.com/Scripting-404/Scripting-404-patch-1/scripts/Piano.lua",
        loaded = false, env = nil,
    },
}

local function loadHubScript(entry)
    if entry.loaded then return true end
    local ok, code = pcall(function()
        return game:HttpGet(entry.url)
    end)
    if not ok or not code then
        notify("Script Hub", "Failed to download " .. entry.name)
        return false
    end

    entry.env = setmetatable({}, { __index = getfenv and getfenv() or _G })
    local fn, err = loadstring(code, entry.name)
    if not fn then
        notify("Script Hub", "Compile error in " .. entry.name)
        return false
    end
    setfenv(fn, entry.env)
    local runOk, runErr = pcall(fn)
    if runOk then
        entry.loaded = true
        notify("Script Hub", entry.name .. " enabled")
        return true
    else
        notify("Script Hub", entry.name .. " error: " .. tostring(runErr))
        return false
    end
end

local function unloadHubScript(entry)
    if not entry.loaded then return end
    if entry.env then
        for _, v in pairs(entry.env) do
            if typeof(v) == "Instance" and v:IsA("ScreenGui") then
                pcall(function() v:Destroy() end)
            end
        end
        for _, gui in ipairs(CoreGui:GetChildren()) do
            if gui:IsA("ScreenGui") and gui.Name ~= "OTS_Overlay" and not string.find(string.lower(gui.Name), "rayfield") then
            end
        end
        entry.env = nil
    end
    entry.loaded = false
    notify("Script Hub", entry.name .. " disabled (rejoin if GUI persists)")
end

for _, entry in ipairs(hubScripts) do
    HubTab:CreateToggle({
        Name = "Enable: " .. entry.name,
        CurrentValue = false,
        Flag = "Hub_" .. entry.name:gsub("%W", "_"),
        Callback = function(v)
            if v then
                loadHubScript(entry)
            else
                unloadHubScript(entry)
            end
        end,
    })
end

HubTab:CreateSection("Actions")

HubTab:CreateButton({
    Name = "Unload All Hub Scripts",
    Callback = function()
        for _, entry in ipairs(hubScripts) do unloadHubScript(entry) end
        notify("Script Hub", "All hub scripts unloaded")
    end,
})

HubTab:CreateButton({
    Name = "Reload All Enabled Scripts",
    Callback = function()
        for _, entry in ipairs(hubScripts) do
            if entry.loaded then
                unloadHubScript(entry)
                task.wait(0.2)
                loadHubScript(entry)
            end
        end
        notify("Script Hub", "Reloaded enabled scripts")
    end,
})

HubTab:CreateLabel("⚠ Scripts are third-party. Unload may not fully remove GUIs — rejoin to be safe.")
WaypointsTab:CreateSection("Create")

WaypointsTab:CreateInput({
    Name = "Waypoint Name", PlaceholderText = "e.g. Spawn, Roof, SafeSpot",
    RemoveTextAfterFocusLost = false, Flag = "WaypointNameInput",
    Callback = function(t) state.newWaypointName = t end,
})

local waypointDropdown = WaypointsTab:CreateDropdown({
    Name = "Saved Waypoints",
    Options = {"None"}, CurrentOption = {"None"}, MultipleOptions = false, Flag = "SavedWaypointsDropdown",
    Callback = function(o)
        local chosen = typeof(o) == "table" and o[1] or o
        state.selectedWaypoint = chosen ~= "None" and chosen or nil
    end,
})

local function getWaypointNames()
    local names = {}
    for n in pairs(state.waypoints) do table.insert(names, n) end
    table.sort(names)
    if #names == 0 then names = {"None"} end
    return names
end

local function refreshWaypoints(selectName)
    local names = getWaypointNames()
    waypointDropdown:Refresh(names, true)
    if selectName and state.waypoints[selectName] then
        state.selectedWaypoint = selectName
        waypointDropdown:Set({ selectName })
    elseif state.selectedWaypoint and not state.waypoints[state.selectedWaypoint] then
        state.selectedWaypoint = names[1] ~= "None" and names[1] or nil
    end
end

WaypointsTab:CreateButton({
    Name = "Save Current Position as Waypoint",
    Callback = function()
        local _, _, hrp = getCharacterParts()
        if not hrp then return end
        local n = state.newWaypointName
        if not n or n:match("^%s*$") then n = "Point_" .. tostring(#getWaypointNames() + 1) end
        local p = hrp.Position
        state.waypoints[n] = { p.X, p.Y, p.Z }
        refreshWaypoints(n)
        notify("Waypoints", "Saved: " .. n)
    end,
})

WaypointsTab:CreateButton({
    Name = "Teleport to Selected Waypoint",
    Callback = function()
        local c = state.selectedWaypoint and state.waypoints[state.selectedWaypoint]
        local _, _, hrp = getCharacterParts()
        if c and hrp then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = CFrame.new(c[1], c[2] + 2, c[3])
            notify("Waypoints", "Teleported to " .. state.selectedWaypoint)
        end
    end,
})

WaypointsTab:CreateButton({
    Name = "Delete Selected Waypoint",
    Callback = function()
        if state.selectedWaypoint and state.waypoints[state.selectedWaypoint] then
            local n = state.selectedWaypoint
            state.waypoints[n] = nil
            state.selectedWaypoint = nil
            refreshWaypoints()
            notify("Waypoints", "Deleted: " .. n)
        end
    end,
})

WaypointsTab:CreateButton({
    Name = "Clear All Waypoints",
    Callback = function()
        table.clear(state.waypoints)
        state.selectedWaypoint = nil
        refreshWaypoints()
        notify("Waypoints", "All waypoints cleared")
    end,
})

MiscTab:CreateSection("Protection")

MiscTab:CreateToggle({
    Name = "Noclip", CurrentValue = false, Flag = "Noclip",
    Callback = function(v) state.noclip = v; applyNoclip(LocalPlayer.Character, v) end,
})

MiscTab:CreateToggle({
    Name = "Anti-Void (Save from Falling)", CurrentValue = false, Flag = "AntiVoidToggle",
    Callback = function(v) state.antiVoid = v end,
})

MiscTab:CreateToggle({
    Name = "Anti-Fling", CurrentValue = false, Flag = "AntiFlingToggle",
    Callback = function(v) state.antiFling = v end,
})

MiscTab:CreateToggle({
    Name = "Anti-Teleport (Lock Position)", CurrentValue = false, Flag = "AntiTpToggle",
    Callback = function(v) state.antiTp = v end,
})

MiscTab:CreateToggle({
    Name = "Anti-AFK", CurrentValue = true, Flag = "AntiAfk",
    Callback = function(v) state.antiAfk = v end,
})

MiscTab:CreateSection("Chat")

MiscTab:CreateInput({
    Name = "Chat Spam Message", PlaceholderText = "OTS on top!",
    RemoveTextAfterFocusLost = false, Flag = "ChatMsgInput",
    Callback = function(t) state.chatMessage = t end,
})

MiscTab:CreateSlider({
    Name = "Chat Spam Delay", Range = {1, 30}, Increment = 1, Suffix = "s",
    CurrentValue = 3, Flag = "ChatDelaySlider",
    Callback = function(v) state.chatDelay = v end,
})

MiscTab:CreateToggle({
    Name = "Chat Spam", CurrentValue = false, Flag = "ChatSpam",
    Callback = function(v)
        state.chatSpam = v
        if v then
            task.spawn(function()
                while state.chatSpam do
                    pcall(function()
                        local ev = game:GetService("ReplicatedStorage")
                            :FindFirstChild("DefaultChatSystemChatEvents")
                        if ev and ev:FindFirstChild("SayMessageRequest") then
                            ev.SayMessageRequest:FireServer(state.chatMessage, "All")
                        end
                    end)
                    task.wait(state.chatDelay)
                end
            end)
        end
    end,
})

MiscTab:CreateSection("Utility")

MiscTab:CreateButton({
    Name = "Copy Current Position",
    Callback = function()
        local _, _, hrp = getCharacterParts()
        if hrp and setclipboard then
            local p = hrp.Position
            setclipboard(string.format("%.1f, %.1f, %.1f", p.X, p.Y, p.Z))
            notify("Misc", "Position copied to clipboard")
        end
    end,
})

MiscTab:CreateButton({
    Name = "Copy Player Info (Name / ID / Team)",
    Callback = function()
        if setclipboard then
            setclipboard(string.format("%s | UserId: %d | Team: %s",
                LocalPlayer.Name, LocalPlayer.UserId,
                LocalPlayer.Team and LocalPlayer.Team.Name or "None"))
            notify("Misc", "Player info copied")
        end
    end,
})

MiscTab:CreateButton({
    Name = "Reset Character",
    Callback = function()
        local _, h = getCharacterParts()
        if h then h.Health = 0 end
    end,
})

MiscTab:CreateButton({
    Name = "Join Discord Server",
    Callback = function()
        if setclipboard then
            setclipboard("https://discord.gg/yourinvite")
            notify("Misc", "Discord invite copied to clipboard")
        end
    end,
})

MiscTab:CreateLabel("Made by Millie & Crispy | OTS Team")

UITab:CreateSection("Theme")

UITab:CreateColorPicker({
    Name = "Accent Color", Color = state.accent, Flag = "AccentPicker",
    Callback = function(v) applyTheme(v) end,
})

UITab:CreateButton({ Name = "Theme: Crimson (Default)", Callback = function() applyTheme(Color3.fromRGB(220, 20, 60)); notify("UI", "Crimson theme applied") end })
UITab:CreateButton({ Name = "Theme: Cyan",   Callback = function() applyTheme(Color3.fromRGB(0, 200, 255)); notify("UI", "Cyan theme applied") end })
UITab:CreateButton({ Name = "Theme: Purple", Callback = function() applyTheme(Color3.fromRGB(150, 60, 255)); notify("UI", "Purple theme applied") end })
UITab:CreateButton({ Name = "Theme: Emerald",Callback = function() applyTheme(Color3.fromRGB(0, 220, 120)); notify("UI", "Emerald theme applied") end })
UITab:CreateButton({ Name = "Theme: Gold",   Callback = function() applyTheme(Color3.fromRGB(255, 190, 60)); notify("UI", "Gold theme applied") end })

UITab:CreateSection("Overlay")

UITab:CreateToggle({
    Name = "Crosshair", CurrentValue = false, Flag = "CrosshairToggle",
    Callback = function(v) state.crosshair = v; crosshairGui.Visible = v end,
})

UITab:CreateToggle({
    Name = "Watermark (FPS)", CurrentValue = true, Flag = "WatermarkToggle",
    Callback = function(v) state.watermark = v; watermark.Visible = v end,
})

UITab:CreateToggle({
    Name = "FOV Circle", CurrentValue = false, Flag = "FOVCircleToggle",
    Callback = function(v)
        state.fovCircle = v
        fovCircle.Visible = v
        fovCircle.Size = UDim2.fromOffset(state.fovRadius * 2, state.fovRadius * 2)
    end,
})

UITab:CreateSlider({
    Name = "FOV Circle Radius", Range = {40, 400}, Increment = 5, Suffix = "px",
    CurrentValue = 120, Flag = "FOVRadiusSlider",
    Callback = function(v)
        state.fovRadius = v
        fovCircle.Size = UDim2.fromOffset(v * 2, v * 2)
    end,
})

UITab:CreateColorPicker({
    Name = "Crosshair / FOV Color", Color = Color3.fromRGB(255, 255, 255), Flag = "OverlayColorPicker",
    Callback = function(v)
        chH.BackgroundColor3 = v
        chV.BackgroundColor3 = v
        fovStroke.Color = v
    end,
})

UITab:CreateSection("Config")

UITab:CreateButton({ Name = "Save Configuration", Callback = function() Rayfield:SaveConfiguration(); notify("UI", "Configuration saved") end })
UITab:CreateButton({ Name = "Load Configuration", Callback = function() Rayfield:LoadConfiguration(); notify("UI", "Configuration loaded") end })

UITab:CreateButton({
    Name = "Destroy UI (Unload)",
    Callback = function()
        clearAllEsp()
        applyNoclip(LocalPlayer.Character, false)
        applyFullbright(false)
        setFreecam(false)
        if camRecoilConn then camRecoilConn:Disconnect() end
        pcall(function() Rayfield:Destroy() end)
        if overlay then overlay:Destroy() end
    end,
})

task.spawn(function()
    local mouseDown = false
    UserInputService.InputBegan:Connect(function(i, gp)
        if not gp and i.UserInputType == Enum.UserInputType.MouseButton1 then mouseDown = true end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 then mouseDown = false end
    end)
    while true do
        if state.pullDownMacro and mouseDown and state.noRecoil then
            local cam = Workspace.CurrentCamera
            if cam and cam.CameraType ~= Enum.CameraType.Scriptable then
                local look = cam.CFrame.LookVector
                local right = cam.CFrame.RightVector
                local down = -Vector3.yAxis
                local delta = (right * 0) + (down * (state.pullDownStrength * 0.0006))
                cam.CFrame = cam.CFrame * CFrame.new(delta)
            end
        end
        task.wait(state.pullDownDelay)
    end
end)

local function captureCharacterDefaults(char)
    applyNoclip(char, false)
    if state.freecam then setFreecam(false) end
    local h = char:WaitForChild("Humanoid", 10)
    if h then
        state.defaultWalkSpeed = h.WalkSpeed
        state.defaultJumpPower = h.JumpPower
    end
    if state.noclip then
        task.wait(0.15)
        applyNoclip(char, true)
    end
    if state.fullbright then applyFullbright(true) end
    if state.sitToggle and h then h.Sit = true end
end

if LocalPlayer.Character then task.spawn(captureCharacterDefaults, LocalPlayer.Character) end

LocalPlayer.CharacterAdded:Connect(function(char)
    task.spawn(captureCharacterDefaults, char)
    if not state.spectating and not state.freecam then
        task.wait(0.2)
        restoreCamera()
    end
end)

Players.PlayerAdded:Connect(function() refreshPlayerDropdown() end)

Players.PlayerRemoving:Connect(function(player)
    removePlayerEsp(player)
    if state.selectedPlayer == player.Name and state.spectating then
        state.spectating = false
        restoreCamera()
    end
    refreshPlayerDropdown()
end)

RunService.Stepped:Connect(function()
    local char = LocalPlayer.Character
    if state.noclip and char then applyNoclip(char, true) end
end)

local espAccum = 0
local fpsAccum, fpsFrames, fpsValue = 0, 0, 0

RunService.RenderStepped:Connect(function(dt)
    local char, humanoid, hrp = getCharacterParts()
    local cam = Workspace.CurrentCamera

    fpsAccum = fpsAccum + dt
    fpsFrames = fpsFrames + 1
    if fpsAccum >= 0.5 then
        fpsValue = math.floor(fpsFrames / fpsAccum)
        fpsAccum, fpsFrames = 0, 0
        if state.watermark then
            watermark.Text = string.format("OTS Hub | FPS: %d | Ping: %dms",
                fpsValue, math.floor(LocalPlayer:GetNetworkPing() * 1000))
        end
    end

    if state.fovCircle then fovCircle.Position = UDim2.fromScale(0.5, 0.5) end

    if state.freecam and cam then
        local rot = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
        local mv = Vector3.zero
        if keys.W then mv += rot.LookVector end
        if keys.S then mv -= rot.LookVector end
        if keys.A then mv -= rot.RightVector end
        if keys.D then mv += rot.RightVector end
        if keys.E then mv += Vector3.yAxis end
        if keys.Q then mv -= Vector3.yAxis end
        if mv.Magnitude > 0 then mv = mv.Unit end
        local boost = (state.sprintEnabled and state.isSprinting) and state.sprintMultiplier or 1
        freecamCFrame = CFrame.new(freecamCFrame.Position + mv * state.freecamSpeed * boost * dt) * rot
        cam.CFrame = freecamCFrame
    end

    if humanoid and hrp then
        if state.enforceWalkSpeed or (state.sprintEnabled and state.isSprinting) then
            local base = state.enforceWalkSpeed and state.walkSpeed or state.defaultWalkSpeed
            local target = (state.sprintEnabled and state.isSprinting) and (base * state.sprintMultiplier) or base
            if humanoid.WalkSpeed ~= target then humanoid.WalkSpeed = target end
        end

        if state.enforceJumpPower then
            humanoid.UseJumpPower = true
            if humanoid.JumpPower ~= state.jumpPower then humanoid.JumpPower = state.jumpPower end
        end

        if state.autoJump and UserInputService:IsKeyDown(Enum.KeyCode.Space) then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end
        if state.bhop and humanoid.FloorMaterial ~= Enum.Material.Air then
            humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
        end

        if humanoid.FloorMaterial ~= Enum.Material.Air and hrp.Position.Y > Workspace.FallenPartsDestroyHeight + 25 then
            lastSafeCFrame = hrp.CFrame
        end
        if state.antiVoid and hrp.Position.Y < Workspace.FallenPartsDestroyHeight + 15 and lastSafeCFrame then
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.CFrame = lastSafeCFrame + Vector3.new(0, 5, 0)
        end

        if state.antiFling then
            local vel = hrp.AssemblyLinearVelocity
            if vel.Magnitude > 200 then hrp.AssemblyLinearVelocity = vel.Unit * 50 end
        end

        if state.antiTp and humanoid.MoveDirection.Magnitude < 0.1 and not state.fly and not state.float then
            if lastSafeCFrame and (hrp.Position - lastSafeCFrame.Position).Magnitude > 30 then
                hrp.CFrame = lastSafeCFrame
            end
        end

        if state.wallWalk and not state.fly and not state.float then
            local ray = Ray.new(hrp.Position, cam.CFrame.LookVector * 6)
            local hit = Workspace:FindPartOnRay(ray, char)
            if hit then
                hrp.AssemblyLinearVelocity = Vector3.new(
                    hrp.AssemblyLinearVelocity.X,
                    math.max(hrp.AssemblyLinearVelocity.Y, 0),
                    hrp.AssemblyLinearVelocity.Z)
            end
        end

        if state.fly and cam and not state.freecam then
            local dir = Vector3.zero
            if keys.W then dir += cam.CFrame.LookVector end
            if keys.S then dir -= cam.CFrame.LookVector end
            if keys.A then dir -= cam.CFrame.RightVector end
            if keys.D then dir += cam.CFrame.RightVector end
            if keys.E then dir += Vector3.yAxis end
            if keys.Q then dir -= Vector3.yAxis end
            if dir.Magnitude > 0 then dir = dir.Unit end

            local bv = hrp:FindFirstChild("FlyBV")
            if not bv then
                bv = Instance.new("BodyVelocity"); bv.Name = "FlyBV"
                bv.MaxForce = Vector3.new(math.huge, math.huge, math.huge); bv.Parent = hrp
            end
            local bg = hrp:FindFirstChild("FlyBG")
            if not bg then
                bg = Instance.new("BodyGyro"); bg.Name = "FlyBG"
                bg.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
                bg.P = 9e4; bg.Parent = hrp
            end
            bv.Velocity = dir * state.flySpeed
            bg.CFrame = cam.CFrame
            humanoid:ChangeState(Enum.HumanoidStateType.Flying)
            local fb = hrp:FindFirstChild("FloatBV"); if fb then fb:Destroy() end
        elseif state.float and not state.freecam then
            local yv = 0
            if keys.E then yv = state.flySpeed end
            if keys.Q then yv = -state.flySpeed end
            local fb = hrp:FindFirstChild("FloatBV")
            if not fb then
                fb = Instance.new("BodyVelocity"); fb.Name = "FloatBV"
                fb.MaxForce = Vector3.new(0, math.huge, 0); fb.Parent = hrp
            end
            fb.Velocity = Vector3.new(0, yv, 0)
            local bv = hrp:FindFirstChild("FlyBV"); if bv then bv:Destroy() end
            local bg = hrp:FindFirstChild("FlyBG"); if bg then bg:Destroy() end
        else
            clearMovementInstances(hrp)
        end
    end

    local targetPlayer = state.selectedPlayer and Players:FindFirstChild(state.selectedPlayer)
    if state.spectating and not state.freecam and cam then
        local tHum = targetPlayer and targetPlayer.Character and targetPlayer.Character:FindFirstChildOfClass("Humanoid")
        if tHum and cam.CameraSubject ~= tHum then cam.CameraSubject = tHum end
    end

    if state.loopTp and hrp and targetPlayer and targetPlayer.Character then
        local tHrp = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
        if tHrp then hrp.CFrame = tHrp.CFrame * CFrame.new(0, 0, 3) end
    end

    if state.attachPlayer and hrp and targetPlayer and targetPlayer.Character then
        local tHrp = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
        if tHrp then
            local w = hrp:FindFirstChild("OTS_AttachWeld")
            if not w then
                w = Instance.new("WeldConstraint")
                w.Name = "OTS_AttachWeld"
                w.Part0 = hrp; w.Part1 = tHrp; w.Parent = hrp
            elseif w.Part1 ~= tHrp then
                w.Part1 = tHrp
            end
        end
    end

    if state.spinPlayer and hrp then
        local bav = hrp:FindFirstChild("SpinBAV")
        if not bav then
            bav = Instance.new("BodyAngularVelocity"); bav.Name = "SpinBAV"
            bav.MaxTorque = Vector3.new(0, math.huge, 0)
            bav.AngularVelocity = Vector3.new(0, 15, 0)
            bav.Parent = hrp
        end
    elseif hrp then
        local bav = hrp:FindFirstChild("SpinBAV"); if bav then bav:Destroy() end
    end

    espAccum = espAccum + dt
    if state.esp and espAccum >= 0.1 then
        espAccum = 0
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer then
                local pChar = player.Character
                local pHrp = pChar and pChar:FindFirstChild("HumanoidRootPart")
                local pHum = pChar and pChar:FindFirstChildOfClass("Humanoid")
                local sameTeam = state.espTeamCheck and LocalPlayer.Team ~= nil and player.Team == LocalPlayer.Team
                if pChar and pHrp and pHum and not sameTeam then
                    local data = espObjects[player]
                    if not data then data = createEsp(player, pChar, pHrp); espObjects[player] = data end
                    if data.highlight.Parent ~= pChar then data.highlight.Parent = pChar end
                    if data.billboard.Parent ~= pChar then data.billboard.Parent = pChar; data.billboard.Adornee = pHrp end
                    if data.box.Parent ~= pChar then data.box.Parent = pChar; data.box.Adornee = pHrp end

                    local dist = hrp and math.floor((hrp.Position - pHrp.Position).Magnitude) or 0
                    data.label.Text = string.format("%s\nHP: %d/%d | %dm",
                        player.DisplayName, math.floor(pHum.Health), math.floor(pHum.MaxHealth), dist)

                    data.highlight.Enabled = true
                    data.billboard.Enabled = state.espShowDetails
                    data.box.Enabled = state.espBox
                    data.tracer.Visible = state.espTracer

                    if state.espTracer then
                        local sp, onScreen = cam:WorldToViewportPoint(pHrp.Position)
                        if onScreen then
                            data.tracer.Position = UDim2.fromOffset(sp.X, sp.Y)
                            local screenBottom = cam.ViewportSize.Y
                            local len = math.abs(screenBottom - sp.Y)
                            data.tracer.Size = UDim2.new(0, 2, 0, len)
                        end
                    end
                else
                    removePlayerEsp(player)
                end
            end
        end
    end

    if state.fullbright then
        Lighting.Ambient = Color3.new(1, 1, 1)
        Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
    end
end)

Rayfield:LoadConfiguration()
notify("OTS Hub", "Loaded successfully — v6.0 Crimson Reborn")
