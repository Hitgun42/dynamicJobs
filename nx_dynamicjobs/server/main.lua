-- Estado Global en Memoria, Seguridad, Permisos y Sincronización
NX = NX or {}
NX.Server = {}
NX.Cache = {
    jobs = {},
    jobsByName = {},
    businesses = {},
    businessesById = {},
    points = {},
    pointsById = {},
    pointsByType = {},
    templateSettings = {},
}

local Server = NX.Server
local U = NX.Utils
local RateLimits = {}

function Server.RateLimit(src, key, ms)
    ms = ms or NX.Config.Security.RateLimitMs or 500
    local now = GetGameTimer()
    local k = ('%s:%s'):format(tostring(src), tostring(key))
    if RateLimits[k] and (now - RateLimits[k]) < ms then return false end
    RateLimits[k] = now
    return true
end

function Server.IsAdmin(src)
    if not src or src <= 0 then return true end
    if IsPlayerAceAllowed(src, NX.Config.Permissions.Ace) then return true end
    for _, ace in ipairs(NX.Config.Permissions.FallbackAces or {}) do
        if IsPlayerAceAllowed(src, ace) then return true end
    end
    if NX.Bridge.Framework and NX.Bridge.Framework.HasAdminGroup(src) then return true end
    return false
end

function Server.ValidateDistance(src, coords, maxDist)
    local ped = GetPlayerPed(src)
    if not ped or ped <= 0 then return false end
    local p = GetEntityCoords(ped)
    return U.Distance3D({ x = p.x, y = p.y, z = p.z }, coords) <= (maxDist or NX.Config.Security.MaxInteractDistance)
end

function Server.SendDiscordLog(title, description, color, fields)
    local dCfg = NX.Config.Discord
    if not dCfg or not dCfg.Enabled then return end
    local url = tostring(dCfg.Webhook or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if url == '' or not url:find('^https://') then return end

    local embed = {
        title = tostring(title or 'NX DynamicJobs'),
        description = tostring(description or ''),
        color = tonumber(color) or 15048717, -- Ámbar por defecto
        fields = type(fields) == 'table' and fields or nil,
        footer = { text = 'NX DynamicJobs · ' .. os.date('%d/%m/%Y %H:%M:%S') },
    }
    local payload = {
        username = dCfg.BotName or 'NX DynamicJobs · Logs',
        avatar_url = (dCfg.Avatar and dCfg.Avatar ~= '') and dCfg.Avatar or nil,
        embeds = { embed },
    }
    PerformHttpRequest(url, function() end, 'POST', json.encode(payload), { ['Content-Type'] = 'application/json' })
end

function Server.Audit(src, action, target, details)
    local ident = (NX.Bridge.Framework and NX.Bridge.Framework.GetIdentifier(src)) or tostring(src)
    local name = (NX.Bridge.Framework and NX.Bridge.Framework.GetPlayerName(src)) or GetPlayerName(src) or 'Consola'
    NX.DB.InsertAudit(ident, name, action, target, details)

    if NX.Config.Discord and NX.Config.Discord.LogAdmin then
        Server.SendDiscordLog('Acción Administrativa', ('**%s** ejecutó `%s`'):format(name, tostring(action)), 3447003, {
            { name = 'Admin', value = ('%s (`%s`)'):format(name, ident), inline = true },
            { name = 'Objetivo', value = tostring(target or '-'), inline = true },
            { name = 'Detalles', value = details and ('```json\n' .. NX.Utils.EncodeJson(details) .. '\n```') or '-', inline = false },
        })
    end
end

function Server.GetTemplateConfig(templateId)
    local def = NX.Templates[templateId]
    local saved = NX.Cache.templateSettings[templateId]
    return {
        id = templateId,
        enabled = saved ~= nil and saved.enabled or true,
        config = (saved and next(saved.config) and saved.config) or {
            jobs = def and def.defaultJobs or {},
            reward = def and def.defaultReward or { cashMin = 200, cashMax = 350, societyMin = 75, societyMax = 120 },
            vehicleModels = def and def.vehicleModels or nil,
            workshopRequired = true,
        },
    }
end

function Server.ReloadCache()
    NX.Cache.jobs = NX.DB.GetAllJobs()
    NX.Cache.jobsByName = {}
    for _, j in ipairs(NX.Cache.jobs) do NX.Cache.jobsByName[j.job_name] = j end

    NX.Cache.businesses = NX.DB.GetAllBusinesses()
    NX.Cache.businessesById = {}
    for _, b in ipairs(NX.Cache.businesses) do NX.Cache.businessesById[b.id] = b end

    NX.Cache.points = NX.DB.GetAllPoints()
    NX.Cache.pointsById = {}
    NX.Cache.pointsByType = {}
    for _, p in ipairs(NX.Cache.points) do
        NX.Cache.pointsById[p.id] = p
        if p.enabled and p.point_type then
            local bucket = NX.Cache.pointsByType[p.point_type]
            if not bucket then
                bucket = {}
                NX.Cache.pointsByType[p.point_type] = bucket
            end
            bucket[#bucket + 1] = p
        end
    end

    NX.Cache.templateSettings = NX.DB.GetTemplateSettings()

    if NX.Cleaning and NX.Cleaning.SyncAllBusinesses then
        NX.Cleaning.SyncAllBusinesses()
    elseif NX.Cleaning and NX.Cleaning.RebuildProps then
        NX.Cleaning.RebuildProps()
    end
end

function Server.GetPointsByType(pType, jobName, businessId, strictExclusive)
    local exclusive, globalPts = {}, {}
    local targetJob = (jobName and jobName ~= '') and tostring(jobName):lower() or nil
    local sourceList = NX.Cache.pointsByType[pType] or {}
    for _, pt in ipairs(sourceList) do
        local bizOk = (not businessId or not pt.business_id or pt.business_id == businessId)
        if bizOk then
            local ptJob = tostring(pt.job_name or ''):lower()
            if targetJob and ptJob == targetJob then
                exclusive[#exclusive + 1] = pt
            elseif ptJob == '' then
                globalPts[#globalPts + 1] = pt
            elseif not targetJob then
                globalPts[#globalPts + 1] = pt
            end
        end
    end
    -- Si strictExclusive = true (ej. talleres de cada mecánico), SOLO devuelve puntos propios de ese job
    if strictExclusive and targetJob then return exclusive end
    -- Si el trabajo/taller tiene puntos exclusivos propios de este tipo, usa ÚNICAMENTE esos puntos
    if #exclusive > 0 then return exclusive end
    return globalPts
end

function Server.BuildSyncPayload()
    -- Payload ligero para cliente (sin polígonos pesados ni metadatos exclusivos de servidor)
    local slimBiz = {}
    for i = 1, #NX.Cache.businesses do
        local b = NX.Cache.businesses[i]
        slimBiz[i] = {
            id = b.id,
            job_name = b.job_name,
            center_x = b.center_x, center_y = b.center_y, center_z = b.center_z,
            bin_x = b.bin_x, bin_y = b.bin_y, bin_z = b.bin_z, bin_h = b.bin_h, bin_model = b.bin_model,
            cleaning_enabled = b.cleaning_enabled,
            dirt_level = b.dirt_level,
            enabled = b.enabled,
        }
    end
    return {
        businesses = slimBiz,
        dirtProps = NX.Cleaning and NX.Cleaning.GetAllProps() or {},
        impoundDepot = Server.GetPointsByType('impound_depot')[1] or nil,
    }
end

function Server.SyncClients(targetSrc)
    local payload = Server.BuildSyncPayload()
    if targetSrc then
        TriggerClientEvent('nx_dynamicjobs:client:syncState', targetSrc, payload)
    else
        TriggerClientEvent('nx_dynamicjobs:client:syncState', -1, payload)
    end
end

function Server.GetOnDutyCount()
    if not NX.Bridge.Framework then return 0 end
    local count = 0
    for _, src in ipairs(NX.Bridge.Framework.GetPlayers()) do
        local j = NX.Bridge.Framework.GetJob(src)
        if j and j.onduty then count = count + 1 end
    end
    return count
end

lib.callback.register('nx_dynamicjobs:server:getSyncState', function()
    return Server.BuildSyncPayload()
end)

AddEventHandler('playerDropped', function()
    local src = source
    for k in pairs(RateLimits) do
        if k:find('^' .. tostring(src) .. ':') then RateLimits[k] = nil end
    end
    if NX.Cleaning and NX.Cleaning.ReleasePlayerLocks then NX.Cleaning.ReleasePlayerLocks(src) end
    if NX.Missions and NX.Missions.OnPlayerDropped then NX.Missions.OnPlayerDropped(src) end
    if NX.Taxi and NX.Taxi.OnPlayerDropped then NX.Taxi.OnPlayerDropped(src) end
    if NX.Scheduler and NX.Scheduler.OnPlayerDropped then NX.Scheduler.OnPlayerDropped(src) end
end)

CreateThread(function()
    NX.DB.Init()
    Server.ReloadCache()
    print(('[nx_dynamicjobs] Listo | Framework: %s | Inv: %s | Society: %s | Keys: %s | Locales: %d | Puntos: %d'):format(
        NX.FrameworkName,
        NX.Bridge.Inventory and NX.Bridge.Inventory.Provider or 'none',
        NX.Bridge.Society and NX.Bridge.Society.Provider or 'none',
        NX.Bridge.VehicleKeys and NX.Bridge.VehicleKeys.Provider or 'native',
        #NX.Cache.businesses, #NX.Cache.points
    ))
    Wait(800)
    Server.SyncClients()
end)
