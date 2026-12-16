-- Módulo Cliente: Asistencia Mecánica (Vehículo 100% DESBLOQUEADO + ox_target inspección/reparación)
NX = NX or {}
NX.ClientMechanic = {}

local Mech = NX.ClientMechanic
local Tracked = {}

local function loadModel(model)
    local h = GetHashKey(model)
    if not IsModelInCdimage(h) then return nil end
    lib.requestModel(h, 4000)
    return HasModelLoaded(h) and h or nil
end

local function driveAwayWithVehicle(ped, veh)
    CreateThread(function()
        if not DoesEntityExist(ped) or not DoesEntityExist(veh) then return end
        pcall(exports.ox_target.removeLocalEntity, exports.ox_target, veh)
        FreezeEntityPosition(ped, false)
        SetEntityInvincible(ped, false)
        SetBlockingOfNonTemporaryEvents(ped, false)
        ClearPedTasks(ped)
        SetVehicleDoorsLocked(veh, 1)
        SetVehicleEngineOn(veh, true, true, false)

        TaskEnterVehicle(ped, veh, 8000, -1, 1.35, 1, 0)
        local deadline = GetGameTimer() + 8500
        while DoesEntityExist(ped) and DoesEntityExist(veh) and not IsPedInVehicle(ped, veh, false) and GetGameTimer() < deadline do
            Wait(250)
        end

        if DoesEntityExist(ped) and DoesEntityExist(veh) then
            if not IsPedInVehicle(ped, veh, false) then
                SetPedIntoVehicle(ped, veh, -1)
            end
            SetVehicleDoorsShut(veh, false)
            TaskVehicleDriveWander(ped, veh, 18.0, 786603)
            SetPedAsNoLongerNeeded(ped)
            SetEntityAsNoLongerNeeded(veh)
        end
    end)
end

function Mech.Cleanup(id, status)
    local t = Tracked[id]
    if not t then return end
    if t.pt and t.pt.remove then pcall(t.pt.remove, t.pt) end
    if t.dropZone then pcall(exports.ox_target.removeZone, exports.ox_target, t.dropZone) end

    if status == 'completed' and t.isRoadside and t.ped and DoesEntityExist(t.ped) and t.veh and DoesEntityExist(t.veh) then
        driveAwayWithVehicle(t.ped, t.veh)
        Tracked[id] = nil
        return
    end

    if t.veh and DoesEntityExist(t.veh) then
        pcall(exports.ox_target.removeLocalEntity, exports.ox_target, t.veh)
        if status == 'completed' then
            SetEntityAsNoLongerNeeded(t.veh)
        else
            DeleteEntity(t.veh)
        end
    end
    if t.ped and DoesEntityExist(t.ped) then
        if status == 'completed' then
            NX.Client.ReleasePedGracefully(t.ped, false)
        else
            DeleteEntity(t.ped)
        end
    end
    Tracked[id] = nil
end

function Mech.CleanupAll()
    for id in pairs(Tracked) do Mech.Cleanup(id) end
end

local function spawnScene(inst)
    local t = Tracked[inst.id]
    if not t or (t.veh and DoesEntityExist(t.veh)) then return end
    local sc = inst.meta and inst.meta.spawnCoords
    if not sc then return end

    local vh = loadModel((inst.meta and inst.meta.vehicleModel) or 'premier') or loadModel('premier')
    if vh then
        local veh = CreateVehicle(vh, sc.x, sc.y, sc.z, sc.heading or 0.0, true, true)
        SetEntityAsMissionEntity(veh, true, true)
        SetVehicleOnGroundProperly(veh)
        SetVehicleEngineHealth(veh, 120.0)
        SetVehicleDoorOpen(veh, 4, false, false)
        SetVehicleIndicatorLights(veh, 0, true)
        SetVehicleIndicatorLights(veh, 1, true)
        SetModelAsNoLongerNeeded(vh)

        -- GARANTÍA CRÍTICA: Vehículo 100% desbloqueado (doble verificación OneSync)
        NX.Bridge.VehicleKeys.ForceUnlock(veh)
        SetTimeout(300, function()
            if DoesEntityExist(veh) then NX.Bridge.VehicleKeys.ForceUnlock(veh) end
        end)
        t.veh = veh

        exports.ox_target:addLocalEntity(veh, {
            {
                name = 'nx_mech_act_' .. tostring(inst.id),
                label = 'Inspeccionar / Reparar vehículo',
                icon = 'fa-solid fa-wrench',
                distance = 3.5,
                onSelect = function()
                    local live = NX.ClientMissions.Get(inst.id)
                    if not live or not live.activeStep then return end
                    if live.currentStep == 1 then
                        local ok = lib.progressCircle({
                            duration = 4000,
                            label = 'Inspeccionando avería...',
                            position = 'bottom',
                            canCancel = true,
                            disable = { move = true, car = true, combat = true },
                            anim = { dict = 'amb@world_human_clipboard@male@base', clip = 'base', flag = 49 },
                        })
                        ClearPedTasks(PlayerPedId())
                        if ok then
                            local f = live.meta and live.meta.fault
                            if f then
                                NX.Client.Notify(NX.L('mech_inspect_done', f.label, f.mode == 'workshop' and 'Llevar al taller' or 'Reparar aquí'), 'inform')
                            end
                            NX.ClientMissions.CompleteStep(inst.id, 1)
                        end
                    elseif live.currentStep == 2 then
                        local step = live.activeStep
                        if #(GetEntityCoords(PlayerPedId()) - vector3(step.coords.x, step.coords.y, step.coords.z)) > (step.radius or 6.5) + 4.0 then
                            NX.Client.Notify('Debes llevar el vehículo al taller marcado en el GPS.', 'error')
                            return
                        end
                        local ok = lib.progressCircle({
                            duration = step.duration or 7000,
                            label = step.label or 'Reparando vehículo...',
                            position = 'bottom',
                            canCancel = true,
                            disable = { move = true, car = true, combat = true },
                            anim = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer', flag = 49 },
                        })
                        ClearPedTasks(PlayerPedId())
                        if ok then
                            SetVehicleFixed(veh)
                            SetVehicleEngineHealth(veh, 1000.0)
                            SetVehicleDoorShut(veh, 4, false)
                            SetVehicleIndicatorLights(veh, 0, false)
                            SetVehicleIndicatorLights(veh, 1, false)
                            -- En taller: desbloquear y abrir puertas delanteras; en carretera: el NPC sube y se va conduciendo
                            NX.Bridge.VehicleKeys.ForceUnlock(veh)
                            SetVehicleDoorsLocked(veh, 1)
                            if live.totalSteps and live.totalSteps >= 3 then
                                SetVehicleDoorOpen(veh, 0, false, false)
                                SetVehicleDoorOpen(veh, 1, false, false)
                                NX.Client.Notify('Vehículo reparado y puertas abiertas. Sácalo al punto exterior del taller para entregarlo.', 'success')
                            elseif t.isRoadside then
                                NX.Client.Notify('Vehículo reparado. El cliente se marcha conduciendo.', 'success')
                            end
                            NX.ClientMissions.CompleteStep(inst.id, 2)
                        end
                    end
                end,
            },
        })
    end

    local ph = loadModel((inst.meta and inst.meta.pedModel) or 'a_m_y_business_01')
    if ph then
        local rad = math.rad((sc.heading or 0.0) + 90.0)
        local px, py = sc.x + math.cos(rad) * 2.2, sc.y + math.sin(rad) * 2.2
        local ped = NX.Client.SpawnGroundPed(ph, px, py, sc.z, sc.heading or 0.0, true)
        SetModelAsNoLongerNeeded(ph)
        if ped and ped ~= 0 then
            TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
            t.ped = ped
        end
    end
end

function Mech.Setup(inst)
    Tracked[inst.id] = Tracked[inst.id] or {}
    local t = Tracked[inst.id]
    t.isRoadside = not (inst.meta and inst.meta.fault and inst.meta.fault.mode == 'workshop')

    if not t.pt then
        local sc = inst.meta and inst.meta.spawnCoords
        if sc then
            t.pt = lib.points.new({
                coords = vector3(sc.x, sc.y, sc.z),
                distance = 60.0,
                onEnter = function() CreateThread(function() spawnScene(inst) end) end,
            })
        end
    end

    if inst.currentStep == 3 and not t.dropZone then
        local dc = inst.meta and inst.meta.dropoffCoords
        if not dc then return end
        t.dropZone = exports.ox_target:addSphereZone({
            coords = vector3(dc.x, dc.y, dc.z),
            radius = math.max(5.0, dc.radius or 6.0),
            debug = NX.Config.Debug,
            options = {
                {
                    name = 'nx_mech_drop_' .. tostring(inst.id),
                    label = 'Dejar vehículo reparado fuera del taller',
                    icon = 'fa-solid fa-car-on',
                    distance = 7.0,
                    onSelect = function()
                        if t.veh and DoesEntityExist(t.veh) then
                            local vDist = #(GetEntityCoords(t.veh) - vector3(dc.x, dc.y, dc.z))
                            if vDist > (dc.radius or 6.0) + 5.0 then
                                NX.Client.Notify('Trae el vehículo reparado hasta este punto exterior del taller.', 'error')
                                return
                            end
                        end
                        local ok = lib.progressCircle({
                            duration = 2500,
                            label = 'Entregando vehículo reparado...',
                            position = 'bottom',
                            canCancel = true,
                            disable = { move = true, car = true, combat = true },
                        })
                        if ok then
                            if t.veh and DoesEntityExist(t.veh) then
                                DeleteEntity(t.veh)
                                t.veh = nil
                            end
                            NX.ClientMissions.CompleteStep(inst.id, 3)
                        end
                    end,
                },
            },
        })
    end
end
