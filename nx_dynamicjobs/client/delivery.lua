-- Módulo Cliente: Repartidor de Comida de TU Local (Ítems Reales 3x3 / 5x5 + NPC esperando + 75% Pago / 25% Robo)
NX = NX or {}
NX.ClientDelivery = {}

local Deliv = NX.ClientDelivery
local Tracked = {}

local function loadModel(model)
    local h = GetHashKey(model)
    if not IsModelInCdimage(h) then return nil end
    lib.requestModel(h, 4000)
    return HasModelLoaded(h) and h or nil
end

function Deliv.Cleanup(id, status)
    local t = Tracked[id]
    if not t then return end
    if t.dropPt and t.dropPt.remove then pcall(t.dropPt.remove, t.dropPt) end
    if t.ped and DoesEntityExist(t.ped) then
        if status == 'completed' or status == 'robbed' then
            NX.Client.ReleasePedGracefully(t.ped, status == 'robbed')
        else
            pcall(exports.ox_target.removeLocalEntity, exports.ox_target, t.ped)
            DeleteEntity(t.ped)
        end
    end
    Tracked[id] = nil
end

function Deliv.CleanupAll()
    for id in pairs(Tracked) do Deliv.Cleanup(id) end
end

local function handlePostDeliveryPed(ped, robbed)
    if not ped or not DoesEntityExist(ped) then return end
    pcall(exports.ox_target.removeLocalEntity, exports.ox_target, ped)
    FreezeEntityPosition(ped, false)
    SetEntityInvincible(ped, false)
    SetBlockingOfNonTemporaryEvents(ped, false)
    ClearPedTasksImmediately(ped)

    if robbed then
        -- El cliente te roba el pedido y sale corriendo sin pagar
        SetPedFleeAttributes(ped, 0, false)
        TaskSmartFleePed(ped, PlayerPedId(), 140.0, -1, false, false)
        SetTimeout(14000, function()
            if DoesEntityExist(ped) then DeleteEntity(ped) end
        end)
    else
        -- El cliente paga y se marcha tranquilo
        TaskWanderStandard(ped, 10.0, 10)
        SetTimeout(8000, function()
            if DoesEntityExist(ped) then DeleteEntity(ped) end
        end)
    end
end

local function spawnCustomer(inst)
    CreateThread(function()
        local t = Tracked[inst.id]
        if not t or t.spawning or (t.ped and DoesEntityExist(t.ped)) then return end
        t.spawning = true

        local dc = inst.meta and inst.meta.dropoffCoords
        if not dc then t.spawning = false return end

        local h = loadModel((inst.meta and inst.meta.pedModel) or 'a_m_y_hipster_01') or loadModel('a_m_y_hipster_01')
        t.spawning = false
        if not h or not Tracked[inst.id] then return end

        local ped = NX.Client.SpawnGroundPed(h, dc.x, dc.y, dc.z, dc.heading or 0.0, true)
        SetModelAsNoLongerNeeded(h)
        if not ped or ped == 0 then return end
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_IMPATIENT', 0, true)
        t.ped = ped

        local packLabel = (inst.meta and inst.meta.packLabel) or 'Pedido'
        exports.ox_target:addLocalEntity(ped, {
            {
                name = 'nx_deliv_drop_' .. tostring(inst.id),
                label = ('Entregar pedido (%s)'):format(packLabel),
                icon = 'fa-solid fa-utensils',
                distance = 3.0,
                onSelect = function()
                    local ok = lib.progressCircle({
                        duration = 2500,
                        label = ('Entregando pedido (%s)...'):format(packLabel),
                        position = 'bottom',
                        canCancel = true,
                        disable = { move = true, car = true, combat = true },
                        anim = { dict = 'mp_common', clip = 'givetake1_a', flag = 49 },
                    })
                    ClearPedTasks(PlayerPedId())
                    if not ok then return end

                    local res = NX.ClientMissions.CompleteStep(inst.id, 1)
                    if res and res.ok then
                        -- Desacoplar el NPC de Tracked para que Cleanup no lo borre antes de huir/caminar
                        local livePed = t.ped
                        t.ped = nil
                        handlePostDeliveryPed(livePed, res.robbed == true)
                    end
                end,
            },
        })
    end)
end

function Deliv.Setup(inst)
    Tracked[inst.id] = Tracked[inst.id] or {}
    local t = Tracked[inst.id]

    if not t.dropPt then
        local dc = inst.meta and inst.meta.dropoffCoords
        if not dc then return end
        local coords = vector3(dc.x, dc.y, dc.z)
        t.dropPt = lib.points.new({
            coords = coords,
            distance = 55.0,
            onEnter = function() spawnCustomer(inst) end,
        })
        if #(GetEntityCoords(cache and cache.ped or PlayerPedId()) - coords) <= 55.0 then
            spawnCustomer(inst)
        end
    end
end
