-- Cliente Principal: Caché local, estado de servicio y comandos
NX = NX or {}
NX.Client = {
    State = { businesses = {}, dirtProps = {}, impoundDepot = nil },
    Job = { name = 'unemployed', grade = 0, onduty = false },
    Missions = {},
    Busy = false,
}

local C = NX.Client

function C.Notify(msg, nType)
    lib.notify({ title = 'NX Dynamic Jobs', description = msg, type = nType or 'inform', duration = 5000 })
end

function C.GetSafeGroundPos(x, y, z)
    RequestCollisionAtCoord(x, y, z)
    for _ = 1, 6 do
        -- 1. Intentar suelo exacto muy cerca de la Z real (nunca 250m para evitar techos)
        for _, dz in ipairs({ 1.2, 2.2, 0.4 }) do
            local found, gz = GetGroundZFor_3dCoord(x, y, z + dz, false)
            if found and gz and math.abs(gz - z) <= 3.5 then
                return x, y, gz
            end
        end
        -- 2. Fallback: acera/navmesh peatonal seguro de GTA V dentro de 5m y ±3m de altura
        local okSafe, safePos = GetSafeCoordForPed(x, y, z, true, 16)
        if okSafe and safePos and #(vector2(safePos.x, safePos.y) - vector2(x, y)) <= 5.0 and math.abs(safePos.z - z) <= 3.0 then
            return safePos.x, safePos.y, safePos.z
        end
        Wait(60)
    end
    return x, y, z
end

function C.SpawnGroundPed(hash, x, y, z, heading, freeze)
    local sx, sy, sz = C.GetSafeGroundPos(x, y, z)
    local ped = CreatePed(4, hash, sx, sy, sz, heading or 0.0, true, true)
    if not DoesEntityExist(ped) then return 0 end

    SetEntityAsMissionEntity(ped, true, true)
    SetBlockingOfNonTemporaryEvents(ped, true)
    SetEntityInvincible(ped, true)
    RequestCollisionAtCoord(sx, sy, sz)

    local waitUntil = GetGameTimer() + 800
    while DoesEntityExist(ped) and not HasCollisionLoadedAroundEntity(ped) and GetGameTimer() < waitUntil do
        Wait(50)
    end

    if DoesEntityExist(ped) then
        local f2, gz2 = GetGroundZFor_3dCoord(sx, sy, sz + 1.5, false)
        local finalZ = (f2 and gz2 and math.abs(gz2 - sz) <= 3.0) and gz2 or sz
        SetEntityCoords(ped, sx, sy, finalZ, false, false, false, false)
        SetEntityHeading(ped, heading or 0.0)
        if freeze then
            Wait(100)
            if DoesEntityExist(ped) then FreezeEntityPosition(ped, true) end
        end
    end
    return ped
end

function C.ReleasePedGracefully(ped, flee)
    if not ped or not DoesEntityExist(ped) then return end
    pcall(exports.ox_target.removeLocalEntity, exports.ox_target, ped)
    FreezeEntityPosition(ped, false)
    SetEntityInvincible(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, false)
    ClearPedTasks(ped)

    if flee then
        SetPedFleeAttributes(ped, 0, false)
        TaskSmartFleePed(ped, PlayerPedId(), 150.0, -1, false, false)
    else
        TaskWanderStandard(ped, 10.0, 10)
    end

    -- Dejar que GTA V lo gestione de forma natural al alejarse (sin desaparecer de golpe)
    SetPedAsNoLongerNeeded(ped)
end

function C.RefreshJob()
    if NX.Bridge.Framework and NX.Bridge.Framework.GetPlayerJob then
        C.Job = NX.Bridge.Framework.GetPlayerJob()
    end
    if NX.ClientCleaning and NX.ClientCleaning.OnJobChanged then
        NX.ClientCleaning.OnJobChanged()
    end
end

function C.RequestSync()
    if NX.Bridge.Framework and NX.Bridge.Framework.GetPlayerJob then
        C.Job = NX.Bridge.Framework.GetPlayerJob()
    end
    local st = lib.callback.await('nx_dynamicjobs:server:getSyncState', false)
    if type(st) == 'table' then
        C.State = st
        if NX.ClientCleaning and NX.ClientCleaning.Rebuild then
            NX.ClientCleaning.Rebuild()
        end
    end
    local my = lib.callback.await('nx_dynamicjobs:server:getMyMissions', false)
    if type(my) == 'table' and NX.ClientMissions then
        NX.ClientMissions.Sync(my)
    end
end

RegisterNetEvent('nx_dynamicjobs:client:syncState', function(payload)
    if type(payload) ~= 'table' then return end
    C.State = payload
    if NX.ClientCleaning and NX.ClientCleaning.Rebuild then NX.ClientCleaning.Rebuild() end
end)

RegisterNetEvent('nx_dynamicjobs:client:notify', function(msg, nType) C.Notify(msg, nType) end)
AddEventHandler('nx_dynamicjobs:client:jobUpdated', function() SetTimeout(150, C.RefreshJob) end)
AddEventHandler('nx_dynamicjobs:client:playerLoaded', function() SetTimeout(1000, C.RequestSync) end)

RegisterCommand(NX.Config.Commands.AdminPanel or 'misionesadmin', function()
    if NX.ClientNUI then NX.ClientNUI.OpenAdmin() end
end, false)

RegisterCommand(NX.Config.Commands.PlayerPanel or 'misiones', function()
    if NX.ClientNUI then NX.ClientNUI.OpenPlayer() end
end, false)

if NX.Config.PlayerPanelKey and NX.Config.PlayerPanelKey ~= '' then
    RegisterKeyMapping(NX.Config.Commands.PlayerPanel or 'misiones', 'Mis misiones dinámicas', 'keyboard', NX.Config.PlayerPanelKey)
end

local function doCancelMission()
    local res = lib.callback.await('nx_dynamicjobs:server:cancelMine', false)
    if res and not res.ok and res.error then C.Notify(res.error, 'error') end
end

RegisterCommand(NX.Config.Commands.CancelMission or 'cancelarmision', doCancelMission, false)
RegisterCommand('salirmision', doCancelMission, false)

CreateThread(function()
    Wait(1500)
    C.RequestSync()
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    SetNuiFocus(false, false)
    lib.hideTextUI()
    if NX.ClientCleaning then NX.ClientCleaning.ClearAll() end
    if NX.ClientMissions then NX.ClientMissions.ClearAll() end
end)
