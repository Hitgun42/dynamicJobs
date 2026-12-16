-- Lógica Servidor de Grúa y Depósito Municipal (Tow & Impound)
NX = NX or {}
NX.Tow = {}

local Tow = NX.Tow

function Tow.CreateOffer(src, jobCfg)
    local tpl = NX.Server.GetTemplateConfig('tow_impound')
    if not tpl.enabled then return false end

    local depots = NX.Server.GetPointsByType('impound_depot', jobCfg.job_name)
    local spawns = NX.Server.GetPointsByType('tow_spawn', jobCfg.job_name)
    if #depots == 0 or #spawns == 0 then return false end

    local depot = depots[1]
    local spawnPt = spawns[math.random(1, #spawns)]
    local models = (tpl.config and type(tpl.config.vehicleModels) == 'table' and #tpl.config.vehicleModels > 0)
        and tpl.config.vehicleModels or NX.Templates.tow_impound.vehicleModels
    local model = models[math.random(1, #models)]
    local dist = math.floor(NX.Utils.Distance3D(spawnPt, depot))

    return NX.Missions.RegisterOffer(src, {
        templateId = 'tow_impound',
        jobName = jobCfg.job_name,
        title = 'Servicio de Grúa y Depósito',
        subtitle = ('Vehículo: %s · %s (~%dm al depósito)'):format(model:upper(), spawnPt.label ~= '' and spawnPt.label or 'Vía pública', dist),
        description = 'Vehículo abandonado/siniestrado (100% desbloqueado). Llévalo al Depósito Municipal.',
        rewardConfig = (tpl.config and tpl.config.reward) or { cashMin = jobCfg.base_cash_min, cashMax = jobCfg.base_cash_max, societyMin = jobCfg.base_society, societyMax = jobCfg.base_society },
        bonusCash = math.floor(dist * 0.05),
        data = {
            vehicleModel = model,
            spawnCoords = { x = spawnPt.x, y = spawnPt.y, z = spawnPt.z, heading = spawnPt.heading },
            depotCoords = { x = depot.x, y = depot.y, z = depot.z, heading = depot.heading, radius = depot.radius or 6.0 },
        },
    })
end

function Tow.BuildSteps(offer)
    local d = offer.data
    return {
        {
            index = 1,
            key = 'tow_pickup',
            label = ('Acudir al %s abandonado'):format(d.vehicleModel:upper()),
            description = 'El vehículo está desbloqueado. Súbelo a tu grúa o condúcelo hasta el Depósito Municipal.',
            coords = d.spawnCoords,
            radius = 8.0,
        },
        {
            index = 2,
            key = 'tow_depot',
            label = 'Entregar en el Depósito Municipal',
            description = NX.L('tow_deliver_hint'),
            coords = d.depotCoords,
            radius = math.max(6.0, d.depotCoords.radius or 6.0),
        },
    }
end
