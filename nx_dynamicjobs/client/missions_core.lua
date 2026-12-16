-- Controlador Cliente de Misiones: GPS, Blips, Limpieza y Tracker en Pantalla
NX = NX or {}
NX.ClientMissions = {}

local M = NX.ClientMissions
local Active = {}
local Blips = {}
local PendingOffer = nil

local GetGameTimer = GetGameTimer
local IsControlJustPressed = IsControlJustPressed
local IsNuiFocused = IsNuiFocused
local IsPauseMenuActive = IsPauseMenuActive

function M.Get(id) return Active[id] end

function M.RespondCurrentOffer(accepted)
    if not PendingOffer then return end
    local o = PendingOffer
    PendingOffer = nil
    SendNUIMessage({ action = 'hideOffer' })
    local ep = o.templateId == 'taxi' and 'nx_dynamicjobs:server:respondTaxiOffer' or 'nx_dynamicjobs:server:respondOffer'
    local res = lib.callback.await(ep, false, o.offerId, accepted == true)
    if res and not res.ok and res.error then
        NX.Client.Notify(res.error, 'error')
    end
end

local function clearBlip(id)
    if Blips[id] and DoesBlipExist(Blips[id]) then RemoveBlip(Blips[id]) end
    Blips[id] = nil
end

local function cleanupModules(id, status)
    clearBlip(id)
    if NX.ClientTow then NX.ClientTow.Cleanup(id, status) end
    if NX.ClientMechanic then NX.ClientMechanic.Cleanup(id, status) end
    if NX.ClientTaxi then NX.ClientTaxi.Cleanup(id, status) end
    if NX.ClientDelivery then NX.ClientDelivery.Cleanup(id, status) end
    if NX.ClientNews then NX.ClientNews.Cleanup(id, status) end
end

function M.ClearAll()
    for id in pairs(Active) do cleanupModules(id) end
    Active = {}
    NX.Client.Missions = {}
    SendNUIMessage({ action = 'updateTracker', missions = {} })
end

function M.SetGPS(id)
    local inst = Active[id]
    if not inst or not inst.activeStep or not inst.activeStep.coords then return end
    SetNewWaypoint(inst.activeStep.coords.x, inst.activeStep.coords.y)
    NX.Client.Notify(NX.L('gps_updated'), 'inform')
end

function M.CompleteStep(id, stepIdx)
    local res = lib.callback.await('nx_dynamicjobs:server:completeStep', false, id, stepIdx)
    if res and not res.ok and res.error then NX.Client.Notify(res.error, 'error') end
    return res
end

local function setupMission(inst)
    clearBlip(inst.id)
    local step = inst.activeStep
    if not step or not step.coords then return end

    local sprite = inst.templateId == 'tow_impound' and 68 or (inst.templateId == 'mechanic' and 446 or (inst.templateId == 'taxi' and 198 or (inst.templateId == 'news' and 184 or 478)))
    local b = AddBlipForCoord(step.coords.x, step.coords.y, step.coords.z)
    SetBlipSprite(b, sprite)
    SetBlipColour(b, 5)
    SetBlipScale(b, 0.9)
    SetBlipRoute(b, true)
    SetBlipRouteColour(b, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(step.label or inst.title)
    EndTextCommandSetBlipName(b)
    Blips[inst.id] = b
    SetNewWaypoint(step.coords.x, step.coords.y)

    if inst.templateId == 'tow_impound' then NX.ClientTow.Setup(inst)
    elseif inst.templateId == 'mechanic' then NX.ClientMechanic.Setup(inst)
    elseif inst.templateId == 'taxi' and NX.ClientTaxi then NX.ClientTaxi.Setup(inst)
    elseif inst.templateId == 'delivery' and NX.ClientDelivery then NX.ClientDelivery.Setup(inst)
    elseif inst.templateId == 'news' and NX.ClientNews then NX.ClientNews.Setup(inst) end
end

function M.Sync(list)
    local seen = {}
    for _, inst in ipairs(list or {}) do
        seen[inst.id] = true
        local prev = Active[inst.id]
        Active[inst.id] = inst
        if not prev or prev.currentStep ~= inst.currentStep then
            setupMission(inst)
        end
    end
    for id in pairs(Active) do
        if not seen[id] then
            cleanupModules(id)
            Active[id] = nil
        end
    end
    NX.Client.Missions = list or {}
    SendNUIMessage({ action = 'updateTracker', missions = NX.Client.Missions })
end

RegisterNetEvent('nx_dynamicjobs:client:syncMissions', function(list) M.Sync(list) end)
RegisterNetEvent('nx_dynamicjobs:client:missionClosed', function(id, status) cleanupModules(id, status) Active[id] = nil end)
RegisterNetEvent('nx_dynamicjobs:client:receiveOffer', function(offer)
    PendingOffer = offer
    SendNUIMessage({ action = 'showOffer', offer = offer })
    NX.Client.Notify(('[E] Aceptar · [Q] Rechazar — %s'):format(offer.title or 'Nueva misión'), 'inform')

    -- Hilo temporal solo mientras hay una oferta activa (0.00ms en reposo)
    local offerId = offer.offerId
    local expiresAt = GetGameTimer() + ((tonumber(offer.timeout) or 45) * 1000)
    CreateThread(function()
        while PendingOffer and PendingOffer.offerId == offerId do
            Wait(0)
            if GetGameTimer() >= expiresAt then
                PendingOffer = nil
                SendNUIMessage({ action = 'hideOffer' })
                break
            end
            if not IsNuiFocused() and not IsPauseMenuActive() then
                if IsControlJustPressed(0, 38) then -- [E] Aceptar
                    M.RespondCurrentOffer(true)
                    break
                elseif IsControlJustPressed(0, 44) then -- [Q] Rechazar
                    M.RespondCurrentOffer(false)
                    break
                end
            end
        end
    end)
end)
