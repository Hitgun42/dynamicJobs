-- Cola Independiente de Solicitudes de Taxi (Privada por cada taxista conectado)
NX = NX or {}
NX.Taxi = {}

local Taxi = NX.Taxi
local U = NX.Utils
local PrivateOffers = {} -- [src] = offer

function Taxi.OfferToDriver(src, jobCfg)
    local tpl = NX.Server.GetTemplateConfig('taxi')
    if not tpl.enabled then return false end
    if PrivateOffers[src] and os.time() < PrivateOffers[src].expiresAt then return false end

    local pts = NX.Server.GetPointsByType('taxi_point', jobCfg.job_name)
    if #pts < 2 then pts = NX.Server.GetPointsByType('delivery_dropoff', jobCfg.job_name) end
    if #pts < 2 then return false end

    local pick = pts[math.random(1, #pts)]
    local dropCandidates = {}
    for _, p in ipairs(pts) do
        if p.id ~= pick.id and U.Distance3D(pick, p) >= 120.0 then
            dropCandidates[#dropCandidates + 1] = p
        end
    end
    if #dropCandidates == 0 then
        for _, p in ipairs(pts) do if p.id ~= pick.id then dropCandidates[#dropCandidates + 1] = p end end
    end
    if #dropCandidates == 0 then return false end

    local drop = dropCandidates[math.random(1, #dropCandidates)]
    local dist = math.floor(U.Distance3D(pick, drop))
    local fare = math.floor((NX.Templates.taxi.baseFare or 120) + (dist / 100.0) * (NX.Templates.taxi.farePer100m or 22))
    local pedModel = NX.Templates.taxi.pedModels[math.random(1, #NX.Templates.taxi.pedModels)]
    local offerId = ('taxi_%d_%d'):format(src, os.time())
    local timeout = NX.Config.Scheduler.OfferTimeout or 45

    PrivateOffers[src] = {
        offerId = offerId,
        src = src,
        jobName = jobCfg.job_name,
        pick = pick,
        drop = drop,
        dist = dist,
        fare = fare,
        pedModel = pedModel,
        rewardConfig = (tpl.config and tpl.config.reward) or { cashMin = jobCfg.base_cash_min, cashMax = jobCfg.base_cash_max, societyMin = jobCfg.base_society, societyMax = jobCfg.base_society },
        expiresAt = os.time() + timeout,
    }

    TriggerClientEvent('nx_dynamicjobs:client:receiveOffer', src, {
        offerId = offerId,
        templateId = 'taxi',
        title = 'Llamada Privada de Taxi',
        subtitle = ('%s -> %s (~%dm)'):format(pick.label ~= '' and pick.label or 'Recogida', drop.label ~= '' and drop.label or 'Destino', dist),
        description = ('Tarifa estimada: $%d · Pasajero NPC esperando.'):format(fare),
        timeout = timeout,
    })
    return true
end

lib.callback.register('nx_dynamicjobs:server:respondTaxiOffer', function(src, offerId, accepted)
    if not NX.Server.RateLimit(src, 'taxi_resp', 400) then return { ok = false } end
    local o = PrivateOffers[src]
    if not o or o.offerId ~= offerId or os.time() > o.expiresAt then
        PrivateOffers[src] = nil
        return { ok = false, error = NX.L('offer_expired') }
    end
    PrivateOffers[src] = nil
    if not accepted then
        TriggerClientEvent('nx_dynamicjobs:client:notify', src, NX.L('offer_rejected'), 'inform')
        return { ok = true }
    end

    local job = NX.Bridge.Framework and NX.Bridge.Framework.GetJob(src)
    if not job or not job.onduty or job.name ~= o.jobName then
        return { ok = false, error = NX.L('not_on_duty') }
    end

    local jobCfg = NX.Cache.jobsByName[o.jobName]
    local socAcc = (jobCfg and jobCfg.job_config and jobCfg.job_config.society_account and jobCfg.job_config.society_account ~= '')
        and jobCfg.job_config.society_account or o.jobName

    NX.Missions.StartInstance(src, {
        templateId = 'taxi',
        title = ('Carrera Taxi (%dm)'):format(o.dist),
        jobName = o.jobName,
        societyAccount = socAcc,
        rewardConfig = o.rewardConfig,
        bonusCash = o.fare,
        steps = {
            { index = 1, key = 'taxi_pickup', label = 'Recoger al pasajero NPC', description = 'Detente junto al cliente para que suba a tu vehículo.', coords = { x = o.pick.x, y = o.pick.y, z = o.pick.z, heading = o.pick.heading }, radius = 8.0 },
            { index = 2, key = 'taxi_dropoff', label = 'Llevar al pasajero a su destino', description = 'Conduce hasta el punto GPS y detente para que baje.', coords = { x = o.drop.x, y = o.drop.y, z = o.drop.z, heading = o.drop.heading }, radius = 9.0 },
        },
        meta = {
            pedModel = o.pedModel,
            pickupCoords = { x = o.pick.x, y = o.pick.y, z = o.pick.z, heading = o.pick.heading },
            dropoffCoords = { x = o.drop.x, y = o.drop.y, z = o.drop.z, heading = o.drop.heading },
        },
    })
    TriggerClientEvent('nx_dynamicjobs:client:notify', src, NX.L('offer_accepted'), 'success')
    return { ok = true }
end)

function Taxi.OnPlayerDropped(src)
    PrivateOffers[src] = nil
end
