-- Módulo Cliente: Taxista (Subida y bajada automática de NPC pasajero)
NX = NX or {}
NX.ClientTaxi = {}

local Taxi = NX.ClientTaxi
local Tracked = {}

local function loadModel(model)
    local h = GetHashKey(model)
    if not IsModelInCdimage(h) then return nil end
    lib.requestModel(h, 4000)
    return HasModelLoaded(h) and h or nil
end

function Taxi.Cleanup(id, status)
    local t = Tracked[id]
    if not t then return end
    if t.pickPt and t.pickPt.remove then pcall(t.pickPt.remove, t.pickPt) end
    if t.dropPt and t.dropPt.remove then pcall(t.dropPt.remove, t.dropPt) end
    if t.ped and DoesEntityExist(t.ped) then
        if status == 'completed' then
            local ped = t.ped
            SetTimeout(1600, function()
                if DoesEntityExist(ped) then NX.Client.ReleasePedGracefully(ped, false) end
            end)
        else
            DeleteEntity(t.ped)
        end
    end
    Tracked[id] = nil
end

function Taxi.CleanupAll()
    for id in pairs(Tracked) do Taxi.Cleanup(id) end
end

local function spawnPassenger(inst)
    CreateThread(function()
        local t = Tracked[inst.id]
        if not t or t.spawning or (t.ped and DoesEntityExist(t.ped)) then return end
        t.spawning = true
        local pc = inst.meta and inst.meta.pickupCoords
        if not pc then t.spawning = false return end
        local h = loadModel((inst.meta and inst.meta.pedModel) or 'a_m_m_business_01')
        t.spawning = false
        if not h or not Tracked[inst.id] then return end
        local ped = NX.Client.SpawnGroundPed(h, pc.x, pc.y, pc.z, pc.heading or 0.0, false)
        SetModelAsNoLongerNeeded(h)
        if not ped or ped == 0 then return end
        TaskStartScenarioInPlace(ped, 'WORLD_HUMAN_STAND_MOBILE', 0, true)
        t.ped = ped
    end)
end

function Taxi.Setup(inst)
    Tracked[inst.id] = Tracked[inst.id] or {}
    local t = Tracked[inst.id]

    if inst.currentStep == 1 and not t.pickPt then
        local pc = inst.meta and inst.meta.pickupCoords
        if not pc then return end
        local pCoords = vector3(pc.x, pc.y, pc.z)
        local nextCheck = 0
        t.pickPt = lib.points.new({
            coords = pCoords,
            distance = 55.0,
            onEnter = function() spawnPassenger(inst) end,
            nearby = function(self)
                if t.boarded or self.currentDistance > 9.0 then return end
                local now = GetGameTimer()
                if now < nextCheck then return end
                nextCheck = now + 250
                if t.ped and DoesEntityExist(t.ped) then
                    local ped = cache and cache.ped or PlayerPedId()
                    local veh = GetVehiclePedIsIn(ped, false)
                    if veh > 0 and GetVehicleMaxNumberOfPassengers(veh) >= 1 and GetEntitySpeed(veh) < 3.0 then
                        t.boarded = true
                        ClearPedTasks(t.ped)
                        local seat = IsVehicleSeatFree(veh, 2) and 2 or (IsVehicleSeatFree(veh, 1) and 1 or 0)
                        TaskEnterVehicle(t.ped, veh, 7000, seat, 1.2, 1, 0)
                        CreateThread(function()
                            local deadline = GetGameTimer() + 7500
                            while DoesEntityExist(t.ped) and not IsPedInVehicle(t.ped, veh, false) and GetGameTimer() < deadline do Wait(250) end
                            if DoesEntityExist(t.ped) and not IsPedInVehicle(t.ped, veh, false) then SetPedIntoVehicle(t.ped, veh, seat) end
                            NX.ClientMissions.CompleteStep(inst.id, 1)
                        end)
                    end
                end
            end,
        })
    elseif inst.currentStep == 2 and not t.dropPt then
        local dc = inst.meta and inst.meta.dropoffCoords
        if not dc then return end
        local nextCheck = 0
        t.dropPt = lib.points.new({
            coords = vector3(dc.x, dc.y, dc.z),
            distance = 45.0,
            nearby = function(self)
                if t.dropped or self.currentDistance > 9.0 then return end
                local now = GetGameTimer()
                if now < nextCheck then return end
                nextCheck = now + 250
                local ped = cache and cache.ped or PlayerPedId()
                local veh = GetVehiclePedIsIn(ped, false)
                if veh > 0 and GetEntitySpeed(veh) < 3.0 then
                    t.dropped = true
                    if t.ped and DoesEntityExist(t.ped) then
                        TaskLeaveVehicle(t.ped, veh, 0)
                        SetTimeout(1500, function() if t.ped and DoesEntityExist(t.ped) then TaskWanderStandard(t.ped, 10.0, 10) end end)
                    end
                    NX.ClientMissions.CompleteStep(inst.id, 2)
                end
            end,
        })
    end
end
