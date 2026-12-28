if not game:IsLoaded() then game.Loaded:Wait() end

local cloneref = cloneref or function(i) return i end
local clonefunction = clonefunction or function(f) return f end
local newcclosure = newcclosure or clonefunction
local Players = cloneref(game:GetService("Players"))
local UIS = cloneref(game:GetService("UserInputService"))
local RS = cloneref(game:GetService("ReplicatedStorage"))
local plr = Players.LocalPlayer
local cam = workspace.CurrentCamera
local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled and not UIS.MouseEnabled

if getgenv().sneeky_silent_aim == nil then getgenv().sneeky_silent_aim = true end
getgenv().sneeky_fov_size = tonumber(getgenv().sneeky_fov_size) or 150
if getgenv().sneeky_wallcheck == nil then getgenv().sneeky_wallcheck = false end

if not (hookfunction and require) then
    warn("Silent aim needs hookfunction and require to work.")
    return
end

local s, gun = pcall(require, RS.Game.Item.Gun)
if not s then return warn("Failed to require RS.Game.Item.Gun: " .. tostring(gun)) end

local s2, gu = pcall(require, RS.Game.GunShop.GunUtils)
if not s2 then return warn("Failed to require RS.Game.GunShop.GunUtils: " .. tostring(gu)) end

local s3, rc = pcall(require, RS.Std.Raycast)
if not s3 then return warn("Failed to require RS.Std.Raycast: " .. tostring(rc)) end

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.IgnoreWater = true

local items = workspace:FindFirstChild("Items")
local vehicles = workspace:FindFirstChild("Vehicles")

local isSameTeam = function(player)
    if player == plr then return true end

    local playerTeam, localTeam = player.Team, plr.Team
    if playerTeam == localTeam then return true end
    if not (playerTeam and localTeam) then return false end

    local playerTeamName, localTeamName = playerTeam.Name, localTeam.Name
    return (playerTeamName == "Police" and localTeamName == "Police") or ((playerTeamName == "Prisoner" or playerTeamName == "Criminal") and (localTeamName == "Prisoner" or localTeamName == "Criminal"))
end

local isVisible = function(part, origin)
    local char = plr.Character
    if not (char and part and origin) then return false, nil end

    local ignore = {char}
    if items then table.insert(ignore, items) end
    if vehicles then table.insert(ignore, vehicles) end
    rp.FilterDescendantsInstances = ignore

    local result = workspace:Raycast(origin, part.Position - origin, rp)
    if not result then return true, nil end

    if part.Parent and result.Instance:IsDescendantOf(part.Parent) then
        return true, result.Instance
    end

    return false, result.Instance
end

local getTarget = function(origin)
    if not getgenv().sneeky_silent_aim then return nil end

    if not origin then
        local char = plr.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        origin = hrp and hrp.Position or cam.CFrame.Position
    end

    local cPart, cDistance = nil, tonumber(getgenv().sneeky_fov_size) or 150

    for _, player in Players:GetPlayers() do
        if player == plr or isSameTeam(player) then continue end

        local char = player.Character
        if not char then continue end

        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if humanoid and humanoid.Health <= 0 then continue end

        local tPart = char:FindFirstChild("Head") or char.PrimaryPart or char:FindFirstChild("HumanoidRootPart")
        if not (tPart and tPart:IsA("BasePart")) then continue end

        local pos, onScreen = cam:WorldToViewportPoint(tPart.Position)
        if not onScreen then continue end

        if getgenv().sneeky_wallcheck then
            local visible, hitPart = isVisible(tPart, origin)
            if not visible then
                local fallback = char.PrimaryPart or char:FindFirstChild("HumanoidRootPart")
                if not fallback then continue end

                visible, hitPart = isVisible(fallback, origin)
                if not visible then continue end
            end

            if hitPart and hitPart:IsA("BasePart") then tPart = hitPart end
        end

        local center = isMobile and Vector2.new(cam.ViewportSize.X / 2, cam.ViewportSize.Y / 2) or UIS:GetMouseLocation()
        local distance = (Vector2.new(pos.X, pos.Y) - center).Magnitude
        if distance < cDistance then
            cPart = tPart
            cDistance = distance
        end
    end

    return cPart
end

local toVector3 = function(origin)
    local t = typeof(origin)
    if t == "Vector3" then return origin end
    if t == "CFrame" then return origin.Position end
    if t == "Instance" and origin:IsA("BasePart") then return origin.Position end
    if t == "table" and typeof(origin.Position) == "Vector3" then return origin.Position end
    return nil
end

local currentSpeed, emitter

local old; old = clonefunction(hookfunction(rawget(gun, "ShootOther"), newcclosure(function(info)
    currentSpeed = rawget(rawget(info, "Config"), "BulletSpeed")
    emitter = rawget(info, "BulletEmitter")
    return old(info)
end)))

local old2; old2 = clonefunction(hookfunction(rawget(gu, "getBulletDirection"), newcclosure(function(origin, ...)
    local originPos = toVector3(origin)
    local c = originPos and getTarget(originPos)

    if c then
        if currentSpeed and emitter then
            local t = (originPos - c.Position).Magnitude / currentSpeed
            local okGravity, gravity = pcall(rawget, emitter, "GravityVector")
            gravity = (okGravity and typeof(gravity) == "Vector3") and gravity or Vector3.zero
            local predicted = c.Position + (c.AssemblyLinearVelocity or Vector3.zero) * t + 0.5 * -gravity * t^2
            return (predicted - originPos).Unit
        end

        return (c.Position - originPos).Unit
    end

    return old2(origin, ...)
end)))

local old3; old3 = clonefunction(hookfunction(rawget(rc, "collidable"), newcclosure(function(origin, ...)
    local originPos = toVector3(origin)
    local c = originPos and getTarget(originPos)

    if c then
        local pos = c.Position
        return {
            ["Instance"] = c,
            ["Position"] = pos,
            ["Distance"] = (pos - originPos).Magnitude,
            ["Material"] = c.Material,
            ["Normal"] = Vector3.new(0, 1, 0)
        }
    end

    return old3(origin, ...)
end)))

local ok, err = pcall(function()
    loadstring(game:HttpGet("https://sneekysscripts.uk/Scripts/UIs/silent_aim.luau"))()(getgenv().sneeky_fov_size or 150, getTarget, true)
end)

if not ok then
    warn("Silent aim UI failed to load: " .. tostring(err))
end