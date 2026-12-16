-- Puente NUI <-> Cliente <-> Servidor + Tracker Minimalista
NX = NX or {}
NX.ClientNUI = {}

local NUI = NX.ClientNUI

function NUI.OpenAdmin()
    local acc = lib.callback.await('nx_dynamicjobs:admin:checkAccess', false)
    if not acc or not acc.allowed then
        NX.Client.Notify(NX.L('no_permission'), 'error')
        return
    end
    local boot = lib.callback.await('nx_dynamicjobs:admin:bootstrap', false)
    if not boot or not boot.ok then return end
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'openAdmin', data = boot.data })
end

function NUI.OpenPlayer()
    local my = lib.callback.await('nx_dynamicjobs:server:getMyMissions', false) or {}
    NX.Client.Missions = my
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'openPlayer', missions = my, job = NX.Client.Job })
end

RegisterNUICallback('closeUI', function(_, cb)
    SetNuiFocus(false, false)
    cb({ ok = true })
end)

local adminEps = {
    'bootstrap', 'saveBusiness', 'deleteBusiness', 'setDirt', 'setBusinessBin',
    'setImpoundDepot', 'savePoint', 'movePointHere', 'seedDefaults', 'deletePoint',
    'saveTemplate', 'saveJob', 'deleteJob', 'cancelLiveMission',
}

for _, ep in ipairs(adminEps) do
    RegisterNUICallback('admin_' .. ep, function(data, cb)
        local res = lib.callback.await('nx_dynamicjobs:admin:' .. ep, false, data or {})
        cb(res or { ok = false, error = 'no_response' })
    end)
end

RegisterNUICallback('captureMyPos', function(_, cb)
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    cb({
        ok = true,
        x = math.floor(c.x * 100) / 100,
        y = math.floor(c.y * 100) / 100,
        z = math.floor(c.z * 100) / 100,
        heading = math.floor(GetEntityHeading(ped) * 10) / 10,
    })
end)

RegisterNUICallback('teleportTo', function(d, cb)
    local acc = lib.callback.await('nx_dynamicjobs:admin:checkAccess', false)
    if not acc or not acc.allowed then cb({ ok = false }) return end
    SetEntityCoords(PlayerPedId(), tonumber(d.x) or 0, tonumber(d.y) or 0, (tonumber(d.z) or 0) + 0.5, false, false, false, false)
    cb({ ok = true })
end)

RegisterNUICallback('startHousingEditor', function(d, cb)
    cb({ ok = true })
    NX.HousingEditor.StartPolygon(d and d.polygon or {}, function(res)
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'housingResult', result = res })
    end)
end)

RegisterNUICallback('startPointEditor', function(d, cb)
    cb({ ok = true })
    NX.HousingEditor.StartPoint(function(res)
        SetNuiFocus(true, true)
        SendNUIMessage({ action = 'pointResult', context = d and d.context or 'point', result = res })
    end)
end)

RegisterNUICallback('startBinPlacer', function(d, cb)
    cb({ ok = true })
    NX.HousingEditor.StartBinPlacer(d and d.model or 'prop_dumpster_01a', function(res)
        SetNuiFocus(true, true)
        SendNUIMessage({
            action = 'binPlacerResult',
            context = d and d.context or 'card',
            bizId = d and d.bizId or 0,
            result = res,
        })
    end)
end)

RegisterNUICallback('respondOffer', function(d, cb)
    local ep = d.templateId == 'taxi' and 'nx_dynamicjobs:server:respondTaxiOffer' or 'nx_dynamicjobs:server:respondOffer'
    local res = lib.callback.await(ep, false, d.offerId, d.accepted == true)
    cb(res or { ok = false })
end)

RegisterNUICallback('playerGPS', function(d, cb)
    NX.ClientMissions.SetGPS(tonumber(d.id) or 0)
    cb({ ok = true })
end)

RegisterNUICallback('playerCancel', function(d, cb)
    local res = lib.callback.await('nx_dynamicjobs:server:cancelMine', false, tonumber(d.id) or 0)
    cb(res or { ok = false })
end)
