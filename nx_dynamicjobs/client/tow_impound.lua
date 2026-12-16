-- Módulo Cliente: Grúa y Depósito Municipal (Vehículos 100% DESBLOQUEADOS garantizados)
NX = NX or {}
NX.ClientTow = {}

local Tow = NX.ClientTow
local Tracked = {} -- [id] = { vehicle, spawnPt, depotZone }

local function loadModel(model)
    local h = GetHashKey(model)
    if not IsModelInCdimage(h) then return nil end
    lib.requestModel(h, 4000)
    return HasModelLoaded(h) and h or nil
end

function Tow.Cleanup(id)
    local t = Tracked[id]
    if not t then return end
    if t.spawnPt and t.spawnPt.remove then pcall(t.spawnPt.remove, t.spawnPt) end
    if t.depotZone then pcall(exports.ox_target.removeZone, exports.ox_target, t.depotZone) end
    if t.vehicle and DoesEntityExist(t.vehicle) then
        pcall(exports.ox_target.removeLocalEntity, exports.ox_target, t.vehicle)
        DeleteEntity(t.vehicle)
    end
    Tracked[id] = nil
end

function Tow.CleanupAll()
    for id in pairs(Tracked) do Tow.Cleanup(id) end
end

local function spawnTowVehicle(inst)
    local t = Tracked[inst.id]
    if not t or (t.vehicle and DoesEntityExist(t.vehicle)) then return end
    local sc = inst.meta and inst.meta.spawnCoords
    if not sc then return end

    local h = loadModel((inst.meta and inst.meta.vehicleModel) or 'premier') or loadModel('premier')
    if not h then return end

    local veh = CreateVehicle(h, sc.x, sc.y, sc.z, sc.heading or 0.0, true, true)
    SetEntityAsMissionEntity(veh, true, true)
    SetVehicleOnGroundProperly(veh)
    SetVehicleIndicatorLights(veh, 0, true)
    SetVehicleIndicatorLights(veh, 1, true)
    SetModelAsNoLongerNeeded(h)

    -- GARANTÍA CRÍTICA: Vehículo 100% desbloqueado + llaves temporales (doble verificación OneSync)
    NX.Bridge.VehicleKeys.ForceUnlock(veh)
    SetTimeout(300, function()
        if DoesEntityExist(veh) then NX.Bridge.VehicleKeys.ForceUnlock(veh) end
    end)
    t.vehicle = veh

    exports.ox_target:addLocalEntity(veh, {
        {
            name = 'nx_tow_prep_' .. tostring(inst.id),
            label = 'Preparar vehículo para traslado al Depósito',
            icon = 'fa-solid fa-truck-tow',
            distance = 3.5,
            onSelect = function()
                local live = NX.ClientMissions.Get(inst.id)
                if not live or live.currentStep ~= 1 then return end
                NX.Bridge.VehicleKeys.ForceUnlock(veh)
                NX.Client.Notify(NX.L('tow_keys_given'), 'success')
                NX.ClientMissions.CompleteStep(inst.id, 1)
            end,
        },
    })
end

function Tow.Setup(inst)
    Tracked[inst.id] = Tracked[inst.id] or {}
    local t = Tracked[inst.id]

    if inst.currentStep == 1 and not t.spawnPt then
        local sc = inst.meta and inst.meta.spawnCoords
        if not sc then return end
        t.spawnPt = lib.points.new({
            coords = vector3(sc.x, sc.y, sc.z),
            distance = 95.0,
            onEnter = function() spawnTowVehicle(inst) end,
        })
    elseif inst.currentStep == 2 and not t.depotZone then
        local dc = inst.meta and inst.meta.depotCoords
        if not dc then return end
        t.depotZone = exports.ox_target:addSphereZone({
            coords = vector3(dc.x, dc.y, dc.z),
            radius = math.max(5.0, dc.radius or 6.0),
            debug = NX.Config.Debug,
            options = {
                {
                    name = 'nx_tow_deliver_' .. tostring(inst.id),
                    label = 'Confirmar entrega en Depósito Municipal',
                    icon = 'fa-solid fa-warehouse',
                    distance = 7.0,
                    onSelect = function()
                        local ok = lib.progressCircle({
                            duration = 3000,
                            label = 'Registrando vehículo en el Depósito...',
                            position = 'bottom',
                            canCancel = true,
                            disable = { move = true, car = true, combat = true },
                        })
                        if ok then
                            if t.vehicle and DoesEntityExist(t.vehicle) then DeleteEntity(t.vehicle) end
                            NX.ClientMissions.CompleteStep(inst.id, 2)
                        end
                    end,
                },
            },
        })
    end
end
