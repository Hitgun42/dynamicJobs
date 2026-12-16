-- Módulo Cliente: Weazel News / Noticias (cargado también vía fallback en delivery.lua para evitar caché de manifest)
NX = NX or {}
if NX.ClientNews then return end
NX.ClientNews = {}

local News = NX.ClientNews
local Tracked = {} -- [id] = { pt, hqZone, peds = {}, props = {}, spawning }

local function loadModel(model)
    local h = GetHashKey(model)
    if not IsModelInCdimage(h) then return nil end
    lib.requestModel(h, 4000)
    return HasModelLoaded(h) and h or nil
end

function News.Cleanup(id, status)
    local t = Tracked[id]
    if not t then return end
    if t.pt and t.pt.remove then pcall(t.pt.remove, t.pt) end
    if t.hqZone then pcall(exports.ox_target.removeZone, exports.ox_target, t.hqZone) end
    if t.filmZone then pcall(exports.ox_target.removeZone, exports.ox_target, t.filmZone) end

    for _, ped in ipairs(t.peds or {}) do
        if DoesEntityExist(ped) then
            if status == 'completed' then
                NX.Client.ReleasePedGracefully(ped, false)
            else
                pcall(exports.ox_target.removeLocalEntity, exports.ox_target, ped)
                DeleteEntity(ped)
            end
        end
    end
    for _, obj in ipairs(t.props or {}) do
        if DoesEntityExist(obj) then DeleteEntity(obj) end
    end
    Tracked[id] = nil
end

function News.CleanupAll()
    for id in pairs(Tracked) do News.Cleanup(id) end
end

local function spawnNewsScene(inst)
    CreateThread(function()
        local t = Tracked[inst.id]
        if not t or t.spawning or (t.peds and #t.peds > 0) then return end
        t.spawning = true

        local sc = inst.meta and inst.meta.sceneCoords
        local ev = inst.meta and inst.meta.event
        if not sc or not ev then t.spawning = false return end

        local h1 = loadModel(ev.mainPed or 'a_m_y_business_01') or loadModel('a_m_y_business_01')
        t.spawning = false
        if not h1 or not Tracked[inst.id] then return end

        local heading = sc.heading or 0.0
        local mainPed = NX.Client.SpawnGroundPed(h1, sc.x, sc.y, sc.z, heading, true)
        SetModelAsNoLongerNeeded(h1)
        if not mainPed or mainPed == 0 then return end

        if ev.mainScenario and ev.mainScenario ~= '' then
            TaskStartScenarioInPlace(mainPed, ev.mainScenario, 0, true)
        end
        t.peds = { mainPed }
        t.props = {}

        -- NPC secundario (acompañante / espectador) si aplica
        if ev.extraPed and ev.extraPed ~= '' then
            local h2 = loadModel(ev.extraPed)
            if h2 then
                local rad = math.rad(heading + 70.0)
                local ex, ey = sc.x + math.cos(rad) * 1.45, sc.y + math.sin(rad) * 1.45
                local extraPed = NX.Client.SpawnGroundPed(h2, ex, ey, sc.z, (heading + 190.0) % 360.0, true)
                SetModelAsNoLongerNeeded(h2)
                if extraPed and extraPed ~= 0 then
                    if ev.extraScenario and ev.extraScenario ~= '' then
                        TaskStartScenarioInPlace(extraPed, ev.extraScenario, 0, true)
                    end
                    t.peds[#t.peds + 1] = extraPed
                end
            end
        end

        -- Props discretos (ej. 2 conos pequeños en obra municipal)
        if ev.cones then
            local ch = loadModel('prop_roadcone02a')
            if ch then
                for _, off in ipairs({ -1.35, 1.35 }) do
                    local rad = math.rad(heading + 90.0)
                    local cx, cy = sc.x + math.cos(rad) * off, sc.y + math.sin(rad) * off
                    local _, _, gz = NX.Client.GetSafeGroundPos(cx, cy, sc.z)
                    local cone = CreateObjectNoOffset(ch, cx, cy, gz, false, false, false)
                    PlaceObjectOnGroundProperly(cone)
                    FreezeEntityPosition(cone, true)
                    t.props[#t.props + 1] = cone
                end
                SetModelAsNoLongerNeeded(ch)
            end
        end

        -- Paso 1: Entrevistar al protagonista con micrófono
        exports.ox_target:addLocalEntity(mainPed, {
            {
                name = 'nx_news_interview_' .. tostring(inst.id),
                label = ev.interviewLabel or 'Entrevistar con micrófono',
                icon = 'fa-solid fa-microphone-lines',
                distance = 3.0,
                canInteract = function()
                    local live = NX.ClientMissions.Get(inst.id)
                    return live and live.currentStep == 1
                end,
                onSelect = function()
                    local ok = lib.progressCircle({
                        duration = 5200,
                        label = ev.interviewProgress or 'Realizando entrevista...',
                        position = 'bottom',
                        canCancel = true,
                        disable = { move = true, car = true, combat = true },
                        anim = { dict = 'missheistdocksprep1hold_cellphone', clip = 'static', flag = 49 },
                        prop = { model = `p_ing_microphonel_01`, bone = 60309, pos = vec3(0.055, 0.05, 0.0), rot = vec3(240.0, 0.0, 0.0) },
                    })
                    ClearPedTasks(PlayerPedId())
                    if ok then
                        NX.Client.Notify('Entrevista registrada. Ahora haz fotos o graba la escena.', 'success')
                        NX.ClientMissions.CompleteStep(inst.id, 1)
                    end
                end,
            },
        })

        -- Paso 2: Fotografiar / Grabar la escena (zona limpia sobre la escena)
        local pCoords = GetEntityCoords(mainPed)
        t.filmZone = exports.ox_target:addSphereZone({
            coords = pCoords,
            radius = 2.6,
            debug = NX.Config.Debug,
            options = {
                {
                    name = 'nx_news_film_' .. tostring(inst.id),
                    label = ev.filmLabel or 'Fotografiar / Grabar escena',
                    icon = 'fa-solid fa-camera',
                    distance = 4.5,
                    canInteract = function()
                        local live = NX.ClientMissions.Get(inst.id)
                        return live and live.currentStep == 2
                    end,
                    onSelect = function()
                        local ok = lib.progressCircle({
                            duration = 4800,
                            label = ev.filmProgress or 'Tomando fotografías del reportaje...',
                            position = 'bottom',
                            canCancel = true,
                            disable = { move = true, car = true, combat = true },
                            anim = { scenario = 'WORLD_HUMAN_PAPARAZZI' },
                        })
                        ClearPedTasks(PlayerPedId())
                        if ok then
                            if t.filmZone then pcall(exports.ox_target.removeZone, exports.ox_target, t.filmZone) t.filmZone = nil end
                            NX.ClientMissions.CompleteStep(inst.id, 2)
                        end
                    end,
                },
            },
        })
    end)
end

function News.Setup(inst)
    Tracked[inst.id] = Tracked[inst.id] or {}
    local t = Tracked[inst.id]

    if not t.pt then
        local sc = inst.meta and inst.meta.sceneCoords
        if sc then
            local coords = vector3(sc.x, sc.y, sc.z)
            t.pt = lib.points.new({
                coords = coords,
                distance = 55.0,
                onEnter = function() spawnNewsScene(inst) end,
            })
            if #(GetEntityCoords(PlayerPedId()) - coords) <= 55.0 then
                spawnNewsScene(inst)
            end
        end
    end

    if inst.currentStep == 3 and not t.hqZone then
        local hq = inst.meta and inst.meta.hqCoords
        if not hq then return end
        t.hqZone = exports.ox_target:addSphereZone({
            coords = vector3(hq.x, hq.y, hq.z),
            radius = math.max(2.5, hq.radius or 3.0),
            debug = NX.Config.Debug,
            options = {
                {
                    name = 'nx_news_hq_' .. tostring(inst.id),
                    label = 'Entregar reportaje en Redacción',
                    icon = 'fa-solid fa-newspaper',
                    distance = 3.5,
                    onSelect = function()
                        local ok = lib.progressCircle({
                            duration = 3200,
                            label = 'Publicando y entregando reportaje...',
                            position = 'bottom',
                            canCancel = true,
                            disable = { move = true, car = true, combat = true },
                            anim = { dict = 'amb@world_human_clipboard@male@base', clip = 'base', flag = 49 },
                        })
                        ClearPedTasks(PlayerPedId())
                        if ok then NX.ClientMissions.CompleteStep(inst.id, 3) end
                    end,
                },
            },
        })
    end
end
