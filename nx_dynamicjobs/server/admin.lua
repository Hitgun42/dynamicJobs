-- API CRUD Simplificada (Cero Fricción) para el Panel de Administración NUI
NX = NX or {}
NX.Admin = {}

local U = NX.Utils

local function reg(name, fn)
    lib.callback.register('nx_dynamicjobs:admin:' .. name, function(src, data)
        if not NX.Server.IsAdmin(src) then return { ok = false, error = NX.L('no_permission') } end
        local ok, res = pcall(fn, src, type(data) == 'table' and data or {})
        if not ok then
            print(('[nx_dynamicjobs] admin.%s error: %s'):format(name, tostring(res)))
            return { ok = false, error = 'error_interno' }
        end
        if type(res) == 'table' and res.ok ~= nil then return res end
        return { ok = true, data = res }
    end)
end

lib.callback.register('nx_dynamicjobs:admin:checkAccess', function(src)
    return { allowed = NX.Server.IsAdmin(src) }
end)

reg('bootstrap', function()
    local summary = NX.DB.GetSummaryAndHistory()
    local templates = {}
    for id, def in pairs(NX.Templates) do
        local cfg = NX.Server.GetTemplateConfig(id)
        templates[#templates + 1] = {
            id = id,
            title = def.title,
            icon = def.icon,
            color = def.color,
            description = def.description,
            enabled = cfg.enabled,
            config = cfg.config,
        }
    end
    table.sort(templates, function(a, b) return a.id < b.id end)

    local avgDirt, cleanCount = 0, 0
    for _, b in ipairs(NX.Cache.businesses) do
        if b.cleaning_enabled then avgDirt = avgDirt + b.dirt_level cleanCount = cleanCount + 1 end
    end
    avgDirt = cleanCount > 0 and math.floor((avgDirt / cleanCount) * 10) / 10 or 0

    return {
        framework = NX.FrameworkName,
        serverJobs = NX.Bridge.Framework and NX.Bridge.Framework.GetServerJobs() or {},
        jobs = NX.Cache.jobs,
        businesses = NX.Cache.businesses,
        points = NX.Cache.points,
        impoundDepot = NX.Server.GetPointsByType('impound_depot')[1] or nil,
        templates = templates,
        live = NX.Missions.GetLiveList(),
        audit = NX.DB.GetAuditLogs(60),
        kpi = {
            active = #NX.Missions.GetLiveList(),
            completed = summary.completed,
            onDuty = NX.Server.GetOnDutyCount(),
            avgDirt = avgDirt,
            totalPaid = summary.totalPaid,
        },
        history = summary.recent,
    }
end)

-- ESTABLECIMIENTOS (HOUSING)
reg('saveBusiness', function(src, d)
    local name = U.SanitizeString(d.name, 128)
    local jobName = U.SanitizeId(d.job_name, 64)
    if name == '' or jobName == '' then return { ok = false, error = 'missing_fields' } end

    local poly = type(d.polygon) == 'table' and d.polygon or {}
    local bounds = U.PolygonBounds(poly)
    local cx = #poly >= 3 and bounds.cx or (tonumber(d.center_x) or 0)
    local cy = #poly >= 3 and bounds.cy or (tonumber(d.center_y) or 0)
    local cz = #poly >= 3 and bounds.cz or (tonumber(d.center_z) or 0)

    local savedId = NX.DB.SaveBusiness({
        id = tonumber(d.id) or 0,
        name = name,
        job_name = jobName,
        society_account = U.SanitizeString(d.society_account, 64) ~= '' and U.SanitizeString(d.society_account, 64) or jobName,
        polygon = poly,
        min_z = tonumber(d.min_z) or (cz - 2.0),
        max_z = tonumber(d.max_z) or (cz + 4.5),
        center_x = cx, center_y = cy, center_z = cz,
        bin_x = tonumber(d.bin_x) or 0, bin_y = tonumber(d.bin_y) or 0,
        bin_z = tonumber(d.bin_z) or 0, bin_h = tonumber(d.bin_h) or 0,
        bin_model = U.SanitizeString(d.bin_model or 'prop_dumpster_01a', 64),
        cleaning_enabled = d.cleaning_enabled == nil and true or U.ToBool(d.cleaning_enabled),
        dirt_level = U.Clamp(d.dirt_level or 25, 0, 100),
        dirt_rate = U.Clamp(d.dirt_rate or 3, 0, 50),
        dirt_interval = U.ClampInt(d.dirt_interval or 300, 30, 86400),
        clean_per_prop = U.Clamp(d.clean_per_prop or 12, 1, 100),
        max_props = U.ClampInt(d.max_props or 10, 1, NX.Config.Cleaning.MaxPropsPerBusiness),
        reward_cash = U.ClampInt(d.reward_cash or 55, 0, 5000),
        enabled = d.enabled == nil and true or U.ToBool(d.enabled),
    })

    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'save_business', name, { id = savedId, job = jobName, vertices = #poly })
    return { id = savedId }
end)

reg('deleteBusiness', function(src, d)
    local id = tonumber(d.id) or 0
    NX.DB.DeleteBusiness(id)
    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'delete_business', '#' .. tostring(id), {})
    return { deleted = true }
end)

reg('setDirt', function(src, d)
    local id = tonumber(d.id) or 0
    local dirt = U.Clamp(d.dirt or 0, 0, 100)
    NX.Cleaning.SetDirt(id, dirt)
    NX.Server.Audit(src, 'set_dirt', 'Local #' .. tostring(id), { dirt = dirt })
    return { dirt = dirt }
end)

-- PUNTOS Y DEPÓSITO MUNICIPAL EN 1 CLIC
reg('setImpoundDepot', function(src, d)
    local existing = NX.Server.GetPointsByType('impound_depot')[1]
    local savedId = NX.DB.SavePoint({
        id = existing and existing.id or 0,
        label = 'Depósito Municipal',
        point_type = 'impound_depot',
        job_name = '',
        x = tonumber(d.x) or 0,
        y = tonumber(d.y) or 0,
        z = tonumber(d.z) or 0,
        heading = tonumber(d.heading) or 0,
        radius = U.Clamp(d.radius or 7.0, 3.0, 25.0),
        enabled = true,
    })
    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'set_impound_depot', 'Depósito Municipal', { x = d.x, y = d.y, z = d.z })
    return { id = savedId }
end)

reg('savePoint', function(src, d)
    local savedId = NX.DB.SavePoint({
        id = tonumber(d.id) or 0,
        label = U.SanitizeString(d.label, 128) ~= '' and U.SanitizeString(d.label, 128) or 'Punto',
        point_type = U.SanitizeId(d.point_type, 32),
        job_name = U.SanitizeId(d.job_name, 64),
        business_id = tonumber(d.business_id) or 0,
        x = tonumber(d.x) or 0, y = tonumber(d.y) or 0, z = tonumber(d.z) or 0,
        heading = tonumber(d.heading) or 0,
        radius = U.Clamp(d.radius or 3.5, 1.0, 25.0),
        meta = type(d.meta) == 'table' and d.meta or {},
        enabled = true,
    })
    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'save_point', d.point_type or 'point', { id = savedId, label = d.label })
    return { id = savedId }
end)

reg('setBusinessBin', function(src, d)
    local id = tonumber(d.id) or 0
    if id <= 0 then return { ok = false, error = 'invalid_business' } end
    local model = U.SanitizeString(d.model or d.bin_model or 'prop_dumpster_01a', 64)
    NX.DB.UpdateBusinessBin(id, tonumber(d.x) or 0, tonumber(d.y) or 0, tonumber(d.z) or 0, tonumber(d.heading) or 0, model)
    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'set_business_bin', 'Local #' .. tostring(id), { x = d.x, y = d.y, z = d.z, heading = d.heading, model = model })
    return { saved = true }
end)

reg('movePointHere', function(src, d)
    local id = tonumber(d.id) or 0
    if id <= 0 then return { ok = false, error = 'invalid_point' } end
    NX.DB.MovePoint(id, tonumber(d.x) or 0, tonumber(d.y) or 0, tonumber(d.z) or 0, tonumber(d.heading) or 0)
    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'move_point', 'Punto #' .. tostring(id), { x = d.x, y = d.y, z = d.z })
    return { moved = true }
end)

reg('seedDefaults', function(src)
    local added = NX.DB.SeedDefaultLocations()
    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'seed_defaults', 'Ubicaciones', { added = added })
    return { added = added }
end)

reg('deletePoint', function(src, d)
    local id = tonumber(d.id) or 0
    NX.DB.DeletePoint(id)
    NX.Server.ReloadCache()
    NX.Server.SyncClients()
    NX.Server.Audit(src, 'delete_point', '#' .. tostring(id), {})
    return { deleted = true }
end)

-- PLANTILLAS PREDEFINIDAS (1 CLIC)
reg('saveTemplate', function(src, d)
    local tid = U.SanitizeId(d.id, 32)
    if not NX.Templates[tid] then return { ok = false, error = 'invalid_template' } end
    local enabled = U.ToBool(d.enabled)
    NX.DB.SaveTemplateSetting(tid, enabled, type(d.config) == 'table' and d.config or {})
    NX.Server.ReloadCache()
    NX.Server.Audit(src, 'save_template', tid, { enabled = enabled })
    return { saved = true }
end)

-- TRABAJOS AUTORIZADOS
reg('saveJob', function(src, d)
    local jobName = U.SanitizeId(d.job_name, 64)
    if jobName == '' then return { ok = false, error = 'job_required' } end
    NX.DB.SaveJob({
        job_name = jobName,
        label = U.SanitizeString(d.label, 128) ~= '' and U.SanitizeString(d.label, 128) or jobName,
        enabled = U.ToBool(d.enabled),
        assign_interval = U.ClampInt(d.assign_interval or 90, 15, 3600),
        max_concurrent = U.ClampInt(d.max_concurrent or 1, 1, 5),
        base_cash_min = U.ClampInt(d.base_cash_min or 180, 0, 25000),
        base_cash_max = U.ClampInt(d.base_cash_max or 320, 0, 25000),
        base_society = U.ClampInt(d.base_society or 75, 0, 25000),
        templates = type(d.templates) == 'table' and d.templates or {},
        job_config = type(d.job_config) == 'table' and d.job_config or {},
    })
    NX.Server.ReloadCache()
    NX.Server.Audit(src, 'save_job', jobName, { enabled = d.enabled })
    return { saved = true }
end)

reg('deleteJob', function(src, d)
    NX.DB.DeleteJob(tonumber(d.id) or 0)
    NX.Server.ReloadCache()
    NX.Server.Audit(src, 'delete_job', '#' .. tostring(d.id), {})
    return { deleted = true }
end)

-- CONTROL EN DIRECTO
reg('cancelLiveMission', function(src, d)
    local ok = NX.Missions.CancelByAdmin(src, d.id)
    return { ok = ok, live = NX.Missions.GetLiveList() }
end)
