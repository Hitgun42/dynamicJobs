-- Repartidor Inteligente de Misiones según trabajadores onDuty
NX = NX or {}
NX.Scheduler = {}

local LastAttempt = {} -- [src] = unixTs

function NX.Scheduler.OnPlayerDropped(src)
    LastAttempt[src] = nil
end

local function templateAllowedForCount(templateId, totalPlayers)
    -- 1. Mínimo de jugadores configurado desde /misionesadmin (Plantillas)
    local tpl = NX.Server.GetTemplateConfig(templateId)
    local tplMin = tonumber(tpl and tpl.config and tpl.config.minPlayers) or 0
    if tplMin > 0 and totalPlayers < tplMin then return false end

    -- 2. Fallback opcional desde config.lua
    local byTpl = NX.Config.Scheduler and NX.Config.Scheduler.MinPlayersByTemplate
    if type(byTpl) == 'table' then
        local req = tonumber(byTpl[templateId]) or 0
        if req > 0 and totalPlayers < req then return false end
    end
    return true
end

local function evaluateWorker(src, job, onDutyByJob, totalPlayers)
    if not job or not job.onduty then return end

    local jobCfg = NX.Cache.jobsByName[job.name]
    if not jobCfg or not jobCfg.enabled then return end

    -- Comprobar mínimo de jugadores conectados en el servidor configurado en /misionesadmin -> Trabajos
    local minOnlineJob = tonumber(jobCfg.job_config and jobCfg.job_config.min_players_online) or 0
    if minOnlineJob > 0 and totalPlayers < minOnlineJob then return end

    -- Comprobar mínimo de empleados de servicio configurados para este trabajo
    local defaultMinDuty = tonumber(NX.Config.Scheduler.MinOnDutyDefault) or 1
    local minOnDuty = tonumber(jobCfg.job_config and jobCfg.job_config.min_on_duty) or defaultMinDuty
    if minOnDuty > 0 and (onDutyByJob[job.name] or 0) < minOnDuty then return end

    if NX.Missions.GetActiveCount(src) >= (jobCfg.max_concurrent or 1) then return end

    local ident = NX.Bridge.Framework.GetIdentifier(src)
    if NX.Missions.IsOnCooldown(ident) then return end

    local now = os.time()
    local interval = tonumber(jobCfg.assign_interval) or NX.Config.Scheduler.DefaultInterval or 90
    if LastAttempt[src] and (now - LastAttempt[src]) < interval then return end
    LastAttempt[src] = now

    local templates = jobCfg.templates or {}
    if #templates == 0 then return end

    -- Prioridad a taxi si está en sus plantillas y cumple el mínimo de jugadores
    if NX.Utils.Contains(templates, 'taxi') and templateAllowedForCount('taxi', totalPlayers) and NX.Taxi.OfferToDriver(src, jobCfg) then return end

    local shuffled = {}
    for _, t in ipairs(templates) do
        if t ~= 'taxi' and templateAllowedForCount(t, totalPlayers) then
            shuffled[#shuffled + 1] = t
        end
    end
    if #shuffled == 0 then return end
    local pick = shuffled[math.random(1, #shuffled)]

    if pick == 'tow_impound' then
        NX.Tow.CreateOffer(src, jobCfg)
    elseif pick == 'mechanic' then
        NX.Missions.CreateMechanicOffer(src, jobCfg)
    elseif pick == 'delivery' then
        NX.Missions.CreateDeliveryOffer(src, jobCfg)
    elseif pick == 'news' then
        NX.Missions.CreateNewsOffer(src, jobCfg)
    end
end

CreateThread(function()
    Wait(5000)
    while true do
        Wait((NX.Config.Scheduler.TickSeconds or 15) * 1000)
        if NX.Config.Scheduler.Enabled and NX.Bridge.Framework then
            local players = NX.Bridge.Framework.GetPlayers()
            local totalPlayers = #players
            local minOnline = tonumber(NX.Config.Scheduler.MinPlayersOnline) or 0
            if totalPlayers > 0 and (minOnline <= 0 or totalPlayers >= minOnline) then
                local onDutyByJob = {}
                local onDutyWorkers = {}
                for i = 1, totalPlayers do
                    local src = players[i]
                    local j = NX.Bridge.Framework.GetJob(src)
                    if j and j.onduty and j.name then
                        onDutyByJob[j.name] = (onDutyByJob[j.name] or 0) + 1
                        onDutyWorkers[#onDutyWorkers + 1] = { src = src, job = j }
                    end
                end
                for i = 1, #onDutyWorkers do
                    local w = onDutyWorkers[i]
                    pcall(evaluateWorker, w.src, w.job, onDutyByJob, totalPlayers)
                end
            end
        end
    end
end)
