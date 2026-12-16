-- Desbloqueo Universal de Vehículos de Misión (Cliente y Servidor)
-- Garantiza SIEMPRE vehículos 100% desbloqueados y entrega llaves temporales en:
-- qbx_vehiclekeys, qb-vehiclekeys, wasabi_carlock y cd_garage.
NX = NX or {}
NX.Bridge = NX.Bridge or {}
local Keys = {}
NX.Bridge.VehicleKeys = Keys

local function started(res) local s = GetResourceState(res) return s == 'started' or s == 'starting' end

local provider = 'native'
if started('qbx_vehiclekeys') then provider = 'qbx'
elseif started('qb-vehiclekeys') then provider = 'qb'
elseif started('wasabi_carlock') then provider = 'wasabi'
elseif started('cd_garage') then provider = 'cd' end

Keys.Provider = provider

if IsDuplicityVersion() then
    function Keys.UnlockAndGiveKeys(src, vehicle)
        if not vehicle or vehicle <= 0 or not DoesEntityExist(vehicle) then return end
        pcall(SetVehicleDoorsLocked, vehicle, 1)
        pcall(function()
            -- Estado exacto de qbx_vehiclekeys: 1 = desbloqueado (igual que abrir con lockpick)
            Entity(vehicle).state:set('doorslockstate', 1, true)
            Entity(vehicle).state:set('nx_unlocked', true, true)
        end)
        if provider == 'qbx' then
            pcall(function() exports.qbx_vehiclekeys:SetLockState(vehicle, 'unlock') end)
            pcall(function() exports.qbx_vehiclekeys:GiveKeys(src, vehicle, true) end)
        end
    end

    RegisterNetEvent('nx_dynamicjobs:server:syncUnlockVehicle', function(netId)
        local src = source
        local veh = NetworkGetEntityFromNetworkId(tonumber(netId) or 0)
        if veh and veh > 0 and DoesEntityExist(veh) then
            Keys.UnlockAndGiveKeys(src, veh)
        end
    end)
else
    function Keys.ForceUnlock(veh)
        if not veh or veh <= 0 or not DoesEntityExist(veh) then return end
        SetVehicleDoorsLocked(veh, 1)
        SetVehicleDoorsLockedForAllPlayers(veh, false)
        SetVehicleNeedsToBeHotwired(veh, false)
        SetVehicleUndriveable(veh, false)
        pcall(function()
            Entity(veh).state:set('doorslockstate', 1, true)
        end)

        local plate = GetVehicleNumberPlateText(veh)
        if plate then plate = plate:gsub('^%s+', ''):gsub('%s+$', '') end

        if provider == 'qbx' then
            pcall(function() lib.callback.await('qbx_vehiclekeys:server:giveKeys', false, VehToNet(veh)) end)
        elseif provider == 'qb' and plate then
            TriggerEvent('vehiclekeys:client:SetOwner', plate)
        elseif provider == 'wasabi' and plate then
            pcall(function() exports.wasabi_carlock:GiveKey(plate) end)
        elseif provider == 'cd' and plate then
            TriggerEvent('cd_garage:AddKeys', plate)
        end

        local netId = NetworkGetNetworkIdFromEntity(veh)
        if netId and netId > 0 then
            TriggerServerEvent('nx_dynamicjobs:server:syncUnlockVehicle', netId)
        end
    end
end
