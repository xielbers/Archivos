local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")

local bountyData = RS:WaitForChild("BountyData")

local SERVER_URL = "http://127.0.0.1:8765/update"

-- Compatibilidad con distintas funciones HTTP de executors
local httpRequest = request or http_request
    or (syn and syn.request)
    or (http and http.request)

if not httpRequest then
    warn("No se encontró una función HTTP compatible en Real.")
    return
end

local function sendBounties()
    local success, result = pcall(function()
        local data = HttpService:JSONDecode(bountyData.Value)
        local output = {}

        for _, playerData in ipairs(data) do
            local player = Players:GetPlayerByUserId(playerData.UserId)

            local displayName = player
                and player.DisplayName
                or playerData.Name

            table.insert(output, {
                DisplayName = displayName,
                Bounty = playerData.Bounty,
                UserId = playerData.UserId
            })
        end

        table.sort(output, function(a, b)
            return a.Bounty > b.Bounty
        end)

        return HttpService:JSONEncode(output)
    end)

    if not success then
        warn("Error leyendo BountyData: " .. tostring(result))
        return
    end

    local sent, response = pcall(function()
        return httpRequest({
            Url = SERVER_URL,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "application/json"
            },
            Body = result
        })
    end)

    if not sent then
        warn("Error enviando datos a la PC: " .. tostring(response))
    end
end

-- Actualización inicial
sendBounties()

-- Actualizar cuando cambien las recompensas
bountyData:GetPropertyChangedSignal("Value"):Connect(sendBounties)

-- También reintentar periódicamente
task.spawn(function()
    while task.wait(3) do
        sendBounties()
    end
end)

print("Bounty Monitor conectado.")