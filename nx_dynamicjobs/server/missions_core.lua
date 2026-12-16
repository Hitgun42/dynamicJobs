-- Núcleo Servidor de Misiones Activas: Validación de fases, Mecánico, Delivery, Tow y Cancelación Instantánea
NX = NX or {}
NX.Missions = {}

local Missions = NX.Missions
local U = NX.Utils

local NextId = 1
local Active = {}        -- [id] = inst
local PlayerActive = {}  -- [src] = { [id] = true }
local PendingOffers = {} -- [offerId] = offer
local Cooldowns = {}     -- [ident] = unixTs

function Missions.GetActiveCount(src)
    return U.TableCount(PlayerActive[src])
end

function Missions.IsOnCooldown(ident)
    return ident and Cooldowns[ident] and os.time() < Cooldowns[ident]
end

local function serialize(inst)
    return {
        id = inst.id,
        templateId = inst.templateId,
        title = inst.title,
        jobName = inst.jobName,
        currentStep = inst.currentStep,
        totalSteps = #inst.steps,
        steps = inst.steps,
        activeStep = inst.steps[inst.currentStep],
        startedAt = inst.startedAt,
        expiresAt = inst.expiresAt,
        meta = inst.meta or {},
    }
end

local function syncPlayer(src)
    local list = {}
    for id in pairs(PlayerActive[src] or {}) do
        if Active[id] then list[#list + 1] = serialize(Active[id]) end
    end
    TriggerClientEvent('nx_dynamicjobs:client:syncMissions', src, list)
end

local function closeMission(inst, status, reward)
    local src = inst.src
    Active[inst.id] = nil
    if PlayerActive[src] then
        PlayerActive[src][inst.id] = nil
        if U.TableCount(PlayerActive[src]) == 0 then PlayerActive[src] = nil end
    end
    Cooldowns[inst.identifier] = os.time() + 45

    local durationSec = math.max(0, os.time() - inst.startedAt)
    local rCash = reward and reward.cash or 0
    local rBank = reward and reward.bank or 0
    local rSoc = reward and reward.society or 0

    NX.DB.InsertHistory({
        template_id = inst.templateId,
        mission_title = inst.title,
        job_name = inst.jobName,
        player_identifier = inst.identifier,
        player_name = inst.playerName,
        status = status,
        reward_cash = rCash,
        reward_bank = rBank,
        reward_society = rSoc,
        duration_sec = durationSec,
    })

    if NX.Config.Discord and NX.Config.Discord.LogMissions then
        local color = status == 'completed' and 2278750 or (status == 'robbed' and 15158332 or 15105570)
        local statusLbl = status == 'completed' and 'Completada' or (status == 'robbed' and 'Robado sin pago (25%)' or tostring(status))
        NX.Server.SendDiscordLog('Misión: ' .. tostring(inst.title), ('Estado: **%s**'):format(statusLbl), color, {
            { name = 'Jugador', value = ('%s (`%s`)'):format(inst.playerName, inst.identifier), inline = true },
            { name = 'Trabajo', value = tostring(inst.jobName), inline = true },
            { name = 'Duración', value = ('%ds'):format(durationSec), inline = true },
            { name = 'Pago', value = ('$%d efectivo · $%d banco · $%d sociedad'):format(rCash, rBank, rSoc), inline = false },
        })
    end

    if GetPlayerPing(src) > 0 then
        TriggerClientEvent('nx_dynamicjobs:client:missionClosed', src, inst.id, status)
        syncPlayer(src)
    end
end

function Missions.StartInstance(src, opts)
    local ident = (NX.Bridge.Framework and NX.Bridge.Framework.GetIdentifier(src)) or tostring(src)
    local pName = (NX.Bridge.Framework and NX.Bridge.Framework.GetPlayerName(src)) or GetPlayerName(src) or 'Jugador'
    local id = NextId
    NextId = NextId + 1

    local inst = {
        id = id,
        src = src,
        identifier = ident,
        playerName = pName,
        templateId = opts.templateId or 'general',
        title = opts.title or 'Misión',
        jobName = opts.jobName or '',
        societyAccount = opts.societyAccount or opts.jobName or '',
        steps = opts.steps or {},
        currentStep = 1,
        rewardConfig = opts.rewardConfig or {},
        bonusCash = tonumber(opts.bonusCash) or 0,
        startedAt = os.time(),
        expiresAt = os.time() + (tonumber(opts.timeout) or 720),
        meta = opts.meta or {},
    }

    Active[id] = inst
    PlayerActive[src] = PlayerActive[src] or {}
    PlayerActive[src][id] = true
    syncPlayer(src)
    return inst
end

function Missions.RegisterOffer(src, offer)
    local offerId = ('%s_%d_%d'):format(offer.templateId, src, os.time())
    local timeout = NX.Config.Scheduler.OfferTimeout or 45
    offer.offerId = offerId
    offer.src = src
    offer.expiresAt = os.time() + timeout
    PendingOffers[offerId] = offer

    TriggerClientEvent('nx_dynamicjobs:client:receiveOffer', src, {
        offerId = offerId,
        templateId = offer.templateId,
        title = offer.title,
        subtitle = offer.subtitle,
        description = offer.description,
        timeout = timeout,
    })
    return true
end

function Missions.CreateMechanicOffer(src, jobCfg)
    local tpl = NX.Server.GetTemplateConfig('mechanic')
    if not tpl.enabled then return false end

    local spawns = NX.Server.GetPointsByType('mechanic_spawn', jobCfg.job_name)
    if #spawns == 0 then spawns = NX.Server.GetPointsByType('tow_spawn', jobCfg.job_name) end
    if #spawns == 0 then return false end

    -- Cada taller usa EXCLUSIVAMENTE su propio punto 'workshop' y 'workshop_dropoff' (nunca el de otro taller)
    local workshops = NX.Server.GetPointsByType('workshop', jobCfg.job_name, nil, true)
    local workshopDrops = NX.Server.GetPointsByType('workshop_dropoff', jobCfg.job_name, nil, true)
    local sp = spawns[math.random(1, #spawns)]
    local fault = NX.Templates.mechanic.faults[math.random(1, #NX.Templates.mechanic.faults)]
    if fault.mode == 'workshop' and (#workshops == 0 or (tpl.config and tpl.config.workshopRequired == false)) then
        fault = NX.Templates.mechanic.faults[1]
    end
    local chosenWorkshop = #workshops > 0 and workshops[math.random(1, #workshops)] or nil
    local chosenDrop = #workshopDrops > 0 and workshopDrops[math.random(1, #workshopDrops)] or nil
    local models = (tpl.config and type(tpl.config.vehicleModels) == 'table' and #tpl.config.vehicleModels > 0)
        and tpl.config.vehicleModels or NX.Templates.mechanic.vehicleModels
    local model = models[math.random(1, #models)]
    local pedModel = NX.Templates.mechanic.pedModels[math.random(1, #NX.Templates.mechanic.pedModels)]

    return Missions.RegisterOffer(src, {
        templateId = 'mechanic',
        jobName = jobCfg.job_name,
        title = 'Asistencia Mecánica en Ruta',
        subtitle = ('Vehículo: %s · %s'):format(model:upper(), sp.label ~= '' and sp.label or 'Carretera'),
        description = ('Incidencia: %s (%s)'):format(fault.label, fault.mode == 'workshop' and 'Requiere taller' or 'En carretera'),
        rewardConfig = (tpl.config and tpl.config.reward) or { cashMin = jobCfg.base_cash_min, cashMax = jobCfg.base_cash_max, societyMin = jobCfg.base_society, societyMax = jobCfg.base_society },
        bonusCash = fault.bonus,
        data = {
            vehicleModel = model,
            pedModel = pedModel,
            fault = fault,
            spawnCoords = { x = sp.x, y = sp.y, z = sp.z, heading = sp.heading },
            workshopCoords = chosenWorkshop and { x = chosenWorkshop.x, y = chosenWorkshop.y, z = chosenWorkshop.z, heading = chosenWorkshop.heading, radius = chosenWorkshop.radius or 5.0 } or nil,
            dropoffCoords = chosenDrop and { x = chosenDrop.x, y = chosenDrop.y, z = chosenDrop.z, heading = chosenDrop.heading, radius = chosenDrop.radius or 6.0 } or nil,
        },
    })
end

local function parseItemPool(rawItems, rawLabels)
    local pool = {}
    local labels = {}
    for lbl in tostring(rawLabels or ''):gmatch('[^,]+') do
        labels[#labels + 1] = U.SanitizeString(lbl, 64)
    end
    local idx = 0
    for it in tostring(rawItems or ''):gmatch('[^,]+') do
        local clean = U.SanitizeString(it, 64)
        if clean ~= '' then
            idx = idx + 1
            local lbl = (labels[idx] and labels[idx] ~= '') and labels[idx] or clean
            pool[#pool + 1] = { item = clean, label = lbl }
        end
    end
    return pool
end

function Missions.CreateDeliveryOffer(src, jobCfg)
    local tpl = NX.Server.GetTemplateConfig('delivery')
    if not tpl.enabled then return false end

    local drops = NX.Server.GetPointsByType('delivery_dropoff', jobCfg.job_name)
    if #drops == 0 then return false end

    local cfg = type(tpl.config) == 'table' and tpl.config or {}
    local jDeliv = (type(jobCfg.job_config) == 'table' and type(jobCfg.job_config.delivery) == 'table') and jobCfg.job_config.delivery or nil

    -- Prioridad 1: Configuración propia dentro del Trabajo (Trabajos -> Editar)
    -- Prioridad 2: Menús globales de la plantilla Delivery
    local selectedMenu = nil
    if jDeliv and ((jDeliv.foodItems and jDeliv.foodItems ~= '') or (jDeliv.drinkItems and jDeliv.drinkItems ~= '')) then
        selectedMenu = {
            foodItem = jDeliv.foodItems or '',
            foodLabel = jDeliv.foodLabels or '',
            drinkItem = jDeliv.drinkItems or '',
            drinkLabel = jDeliv.drinkLabels or '',
        }
    else
        local menus = (type(cfg.jobMenus) == 'table' and #cfg.jobMenus > 0) and cfg.jobMenus or NX.Templates.delivery.defaultMenus
        local jobKey = tostring(jobCfg.job_name or ''):lower()
        local exactMatches, fallbackMatches = {}, {}
        for _, m in ipairs(menus) do
            local mJob = tostring(m.job or '*'):lower()
            if mJob == jobKey then
                exactMatches[#exactMatches + 1] = m
            elseif mJob == '*' or mJob == '' then
                fallbackMatches[#fallbackMatches + 1] = m
            end
        end
        local poolMenus = #exactMatches > 0 and exactMatches or (#fallbackMatches > 0 and fallbackMatches or { menus[1] })
        selectedMenu = poolMenus[math.random(1, #poolMenus)]
    end

    -- Elegir tamaño de pedido (ej. 3 -> 3x3, 5 -> 5x5)
    local sizes = (jDeliv and type(jDeliv.orderSizes) == 'table' and #jDeliv.orderSizes > 0) and jDeliv.orderSizes
        or ((type(cfg.orderSizes) == 'table' and #cfg.orderSizes > 0) and cfg.orderSizes or NX.Templates.delivery.orderSizes)
    local qty = U.ClampInt(sizes[math.random(1, #sizes)] or 3, 1, 25)

    local foodPool = parseItemPool(selectedMenu and selectedMenu.foodItem or '', selectedMenu and selectedMenu.foodLabel or '')
    local drinkPool = parseItemPool(selectedMenu and selectedMenu.drinkItem or '', selectedMenu and selectedMenu.drinkLabel or '')

    local requiredItems = {}
    if #foodPool > 0 and #drinkPool > 0 then
        local f = foodPool[math.random(1, #foodPool)]
        local d = drinkPool[math.random(1, #drinkPool)]
        requiredItems[1] = { item = f.item, label = f.label, count = qty }
        if d.item ~= f.item then
            requiredItems[2] = { item = d.item, label = d.label, count = qty }
        end
    else
        local combined = #foodPool > 0 and foodPool or drinkPool
        if #combined >= 2 then
            local i1 = math.random(1, #combined)
            local i2 = math.random(1, #combined - 1)
            if i2 >= i1 then i2 = i2 + 1 end
            requiredItems[1] = { item = combined[i1].item, label = combined[i1].label, count = qty }
            requiredItems[2] = { item = combined[i2].item, label = combined[i2].label, count = qty }
        elseif #combined == 1 then
            requiredItems[1] = { item = combined[1].item, label = combined[1].label, count = qty }
        else
            requiredItems[1] = { item = 'burger', label = 'Hamburguesa', count = qty }
        end
    end

    local packLabel = (#requiredItems >= 2) and ('%dx%d'):format(qty, qty) or ('%dx'):format(qty)
    local parts = {}
    local totalUnits = 0
    for _, r in ipairs(requiredItems) do
        parts[#parts + 1] = ('%dx %s'):format(r.count, r.label)
        totalUnits = totalUnits + r.count
    end
    local orderSummary = table.concat(parts, ' + ')

    local dPt = drops[math.random(1, #drops)]
    local pedModel = NX.Templates.delivery.pedModels[math.random(1, #NX.Templates.delivery.pedModels)]
    local pricePerUnit = U.ClampInt((jDeliv and jDeliv.pricePerUnit ~= nil) and jDeliv.pricePerUnit or (cfg.pricePerUnit or NX.Templates.delivery.pricePerUnit or 40), 0, 2000)
    local payChance = U.ClampInt((jDeliv and jDeliv.payChance ~= nil) and jDeliv.payChance or (cfg.payChance ~= nil and cfg.payChance or NX.Templates.delivery.payChance or 75), 0, 100)

    return Missions.RegisterOffer(src, {
        templateId = 'delivery',
        jobName = jobCfg.job_name,
        title = ('Pedido de tu Local (%s)'):format(packLabel),
        subtitle = ('Cliente en: %s'):format(dPt.label ~= '' and dPt.label or 'Punto de entrega'),
        description = ('Prepara en tu local: %s y llévalo al cliente.'):format(orderSummary),
        rewardConfig = (cfg.reward) or { cashMin = jobCfg.base_cash_min, cashMax = jobCfg.base_cash_max, societyMin = jobCfg.base_society, societyMax = jobCfg.base_society },
        bonusCash = totalUnits * pricePerUnit,
        data = {
            order = orderSummary,
            packLabel = packLabel,
            requiredItems = requiredItems,
            payChance = payChance,
            pedModel = pedModel,
            dropoffCoords = { x = dPt.x, y = dPt.y, z = dPt.z, heading = dPt.heading, radius = dPt.radius or 3.5 },
        },
    })
end

function Missions.CreateNewsOffer(src, jobCfg)
    local tpl = NX.Server.GetTemplateConfig('news')
    if not tpl.enabled then return false end

    local pts = NX.Server.GetPointsByType('news_point', jobCfg.job_name)
    if #pts == 0 then pts = NX.Server.GetPointsByType('taxi_point', jobCfg.job_name) end
    if #pts == 0 then pts = NX.Server.GetPointsByType('delivery_dropoff', jobCfg.job_name) end
    if #pts == 0 then return false end

    local hqPts = NX.Server.GetPointsByType('news_hq', jobCfg.job_name, nil, true)
    local chosenHq = #hqPts > 0 and hqPts[math.random(1, #hqPts)] or nil
    local pt = pts[math.random(1, #pts)]
    local events = NX.Templates.news.events
    local ev = events[math.random(1, #events)]

    return Missions.RegisterOffer(src, {
        templateId = 'news',
        jobName = jobCfg.job_name,
        title = ('Weazel News: %s'):format(ev.title),
        subtitle = ('Ubicación: %s'):format(pt.label ~= '' and pt.label or 'Vía pública'),
        description = ev.description,
        rewardConfig = (tpl.config and tpl.config.reward) or { cashMin = jobCfg.base_cash_min, cashMax = jobCfg.base_cash_max, societyMin = jobCfg.base_society, societyMax = jobCfg.base_society },
        bonusCash = ev.bonus or 50,
        data = {
            event = ev,
            sceneCoords = { x = pt.x, y = pt.y, z = pt.z, heading = pt.heading, radius = pt.radius or 4.0 },
            hqCoords = chosenHq and { x = chosenHq.x, y = chosenHq.y, z = chosenHq.z, heading = chosenHq.heading, radius = chosenHq.radius or 3.0 } or nil,
        },
    })
end

lib.callback.register('nx_dynamicjobs:server:respondOffer', function(src, offerId, accepted)
    if not NX.Server.RateLimit(src, 'offer_resp', 400) then return { ok = false } end
    local o = PendingOffers[offerId]
    if not o or o.src ~= src or os.time() > o.expiresAt then
        PendingOffers[offerId] = nil
        return { ok = false, error = NX.L('offer_expired') }
    end
    PendingOffers[offerId] = nil

    if not accepted then
        TriggerClientEvent('nx_dynamicjobs:client:notify', src, NX.L('offer_rejected'), 'inform')
        return { ok = true }
    end

    local job = NX.Bridge.Framework and NX.Bridge.Framework.GetJob(src)
    if not job or not job.onduty or job.name ~= o.jobName then
        return { ok = false, error = NX.L('not_on_duty') }
    end

    local steps = {}
    if o.templateId == 'tow_impound' then
        steps = NX.Tow.BuildSteps(o)
    elseif o.templateId == 'mechanic' then
        local d = o.data
        steps = {
            { index = 1, key = 'mech_inspect', label = 'Inspeccionar vehículo averiado', description = 'Usa ox_target sobre el vehículo (está desbloqueado) para diagnosticar.', coords = d.spawnCoords, radius = 6.0 },
            {
                index = 2,
                key = 'mech_repair',
                label = d.fault.mode == 'workshop' and 'Reparar vehículo en el taller' or 'Reparar avería en carretera',
                description = d.fault.mode == 'workshop' and 'Traslada el coche al taller marcado y repáralo allí.' or ('Repara: ' .. d.fault.label),
                coords = (d.fault.mode == 'workshop' and d.workshopCoords) or d.spawnCoords,
                radius = 6.5,
                duration = d.fault.duration,
            },
        }
        if d.fault.mode == 'workshop' and d.dropoffCoords then
            steps[3] = {
                index = 3,
                key = 'mech_dropoff',
                label = 'Sacar y dejar el vehículo fuera del taller',
                description = 'Saca el coche reparado al punto exterior marcado en el GPS para entregarlo.',
                coords = d.dropoffCoords,
                radius = math.max(5.5, d.dropoffCoords.radius or 6.0),
            }
        end
    elseif o.templateId == 'delivery' then
        local d = o.data
        steps = {
            {
                index = 1,
                key = 'delivery_dropoff',
                label = ('Entregar %s (%s)'):format(d.packLabel or 'pedido', d.order or ''),
                description = ('Prepara en tu local %s y entrégalo al cliente que te espera en el GPS.'):format(d.order or 'el pedido'),
                coords = d.dropoffCoords,
                radius = 4.0,
            },
        }
    elseif o.templateId == 'news' then
        local d = o.data
        local ev = d.event or {}
        steps = {
            {
                index = 1,
                key = 'news_interview',
                label = ev.interviewLabel or 'Entrevistar protagonista',
                description = ev.description or 'Acude a la escena y entrevista con micrófono.',
                coords = d.sceneCoords,
                radius = 5.0,
            },
            {
                index = 2,
                key = 'news_film',
                label = ev.filmLabel or 'Fotografiar / Grabar la escena',
                description = 'Usa ox_target en la escena para tomar fotos o grabar el reportaje.',
                coords = d.sceneCoords,
                radius = 5.5,
            },
        }
        if d.hqCoords then
            steps[3] = {
                index = 3,
                key = 'news_hq',
                label = 'Entregar reportaje en Redacción',
                description = 'Vuelve a la sede de noticias para publicar el reportaje.',
                coords = d.hqCoords,
                radius = math.max(3.5, d.hqCoords.radius or 3.5),
            }
        end
    end

    local jobCfg = NX.Cache.jobsByName[o.jobName]
    local socAcc = (jobCfg and jobCfg.job_config and jobCfg.job_config.society_account and jobCfg.job_config.society_account ~= '')
        and jobCfg.job_config.society_account or o.jobName

    Missions.StartInstance(src, {
        templateId = o.templateId,
        title = o.title,
        jobName = o.jobName,
        societyAccount = socAcc,
        rewardConfig = o.rewardConfig,
        bonusCash = o.bonusCash,
        steps = steps,
        meta = o.data,
    })

    TriggerClientEvent('nx_dynamicjobs:client:notify', src, NX.L('offer_accepted'), 'success')
    return { ok = true }
end)

lib.callback.register('nx_dynamicjobs:server:completeStep', function(src, instanceId, stepIndex)
    if not NX.Server.RateLimit(src, 'step_done', 500) then
        return { ok = false, error = NX.L('rate_limited') }
    end
    local inst = Active[tonumber(instanceId) or 0]
    if not inst or inst.src ~= src or inst.currentStep ~= tonumber(stepIndex) then
        return { ok = false, error = 'invalid_step' }
    end
    local job = NX.Bridge.Framework and NX.Bridge.Framework.GetJob(src)
    if not job or not job.onduty or job.name ~= inst.jobName then
        return { ok = false, error = NX.L('not_on_duty') }
    end
    local step = inst.steps[inst.currentStep]
    local maxDist = math.max(NX.Config.Security.MaxVehicleDistance, (step.radius or 5.0) + 8.0)
    if not NX.Server.ValidateDistance(src, step.coords, maxDist) then
        return { ok = false, error = NX.L('too_far') }
    end

    if inst.currentStep < #inst.steps then
        inst.currentStep = inst.currentStep + 1
        syncPlayer(src)
        return { ok = true, finished = false, nextStep = inst.currentStep }
    end

    -- Entrega real de comida del local (verifica ítems, los retira y aplica 75% pago / 25% robo)
    if inst.templateId == 'delivery' then
        local reqs = (inst.meta and type(inst.meta.requiredItems) == 'table') and inst.meta.requiredItems or {}
        if #reqs > 0 and NX.Bridge.Inventory then
            local missing = {}
            for _, req in ipairs(reqs) do
                local have = NX.Bridge.Inventory.GetItemCount(src, req.item)
                if have < req.count then
                    missing[#missing + 1] = ('%dx %s'):format(req.count - have, req.label or req.item)
                end
            end
            if #missing > 0 then
                return { ok = false, error = ('Te faltan ítems del pedido: %s'):format(table.concat(missing, ', ')) }
            end
            for _, req in ipairs(reqs) do
                local removed = NX.Bridge.Inventory.RemoveItem(src, req.item, req.count)
                if not removed then
                    return { ok = false, error = ('No se pudo entregar %s de tu inventario.'):format(req.label or req.item) }
                end
            end
        end

        local payChance = U.ClampInt((inst.meta and inst.meta.payChance) ~= nil and inst.meta.payChance or 75, 0, 100)
        local robbed = math.random(1, 100) > payChance
        if robbed then
            closeMission(inst, 'robbed', nil)
            TriggerClientEvent('nx_dynamicjobs:client:notify', src, '¡El cliente te ha robado el pedido y ha salido corriendo sin pagarte!', 'error')
            return { ok = true, finished = true, robbed = true }
        end
    end

    local granted = NX.Rewards.Grant(src, inst.rewardConfig, inst.societyAccount, inst.bonusCash, 'nx_dynamicjobs:' .. inst.templateId)
    closeMission(inst, 'completed', granted)
    TriggerClientEvent('nx_dynamicjobs:client:notify', src, NX.L('mission_completed', inst.title), 'success')
    return { ok = true, finished = true, robbed = false, reward = granted }
end)

lib.callback.register('nx_dynamicjobs:server:cancelMine', function(src, instanceId)
    if not NX.Config.Scheduler.AllowPlayerCancel then return { ok = false, error = 'disabled' } end
    local inst = instanceId and Active[tonumber(instanceId)] or nil
    if not inst or inst.src ~= src then
        for id in pairs(PlayerActive[src] or {}) do inst = Active[id] break end
    end
    if not inst then return { ok = false, error = NX.L('no_active_mission') } end
    closeMission(inst, 'cancelled', nil)
    TriggerClientEvent('nx_dynamicjobs:client:notify', src, NX.L('mission_cancelled'), 'inform')
    return { ok = true }
end)

lib.callback.register('nx_dynamicjobs:server:getMyMissions', function(src)
    local list = {}
    for id in pairs(PlayerActive[src] or {}) do
        if Active[id] then list[#list + 1] = serialize(Active[id]) end
    end
    return list
end)

function Missions.GetLiveList()
    local out = {}
    local now = os.time()
    for _, inst in pairs(Active) do
        out[#out + 1] = {
            id = inst.id,
            templateId = inst.templateId,
            title = inst.title,
            jobName = inst.jobName,
            playerName = inst.playerName,
            playerIdentifier = inst.identifier,
            currentStep = inst.currentStep,
            totalSteps = #inst.steps,
            remainingSec = math.max(0, inst.expiresAt - now),
        }
    end
    return out
end

function Missions.CancelByAdmin(adminSrc, instanceId)
    local inst = Active[tonumber(instanceId) or 0]
    if not inst then return false end
    local pSrc = inst.src
    closeMission(inst, 'admin_cancelled', nil)
    if GetPlayerPing(pSrc) > 0 then
        TriggerClientEvent('nx_dynamicjobs:client:notify', pSrc, NX.L('mission_admin_cancelled'), 'error')
    end
    NX.Server.Audit(adminSrc, 'cancel_live_mission', inst.title, { player = inst.playerName, id = instanceId })
    return true
end

function Missions.OnPlayerDropped(src)
    for oid, o in pairs(PendingOffers) do if o.src == src then PendingOffers[oid] = nil end end
    local ids = {}
    for id in pairs(PlayerActive[src] or {}) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do
        if Active[id] then closeMission(Active[id], 'cancelled', nil) end
    end
end

-- Comando administrativo para forzar una misión a un jugador: /forzarmision [id] [tow_impound|mechanic|taxi|delivery]
RegisterCommand('forzarmision', function(src, args)
    if src > 0 and not NX.Server.IsAdmin(src) then
        TriggerClientEvent('nx_dynamicjobs:client:notify', src, NX.L('no_permission'), 'error')
        return
    end
    local targetId = tonumber(args[1]) or src
    if not targetId or targetId <= 0 or GetPlayerPing(targetId) <= 0 then
        if src > 0 then TriggerClientEvent('nx_dynamicjobs:client:notify', src, 'Uso: /forzarmision [ID jugador] [tow_impound|mechanic|taxi|delivery]', 'error') end
        return
    end

    local job = NX.Bridge.Framework and NX.Bridge.Framework.GetJob(targetId)
    local jobName = (job and job.name) or 'unemployed'
    local jobCfg = NX.Cache.jobsByName[jobName] or {
        job_name = jobName,
        base_cash_min = 200,
        base_cash_max = 350,
        base_society = 80,
        templates = { 'mechanic', 'tow_impound', 'taxi', 'delivery' },
    }

    local reqType = args[2] and tostring(args[2]):lower() or ''
    if reqType == 'grua' or reqType == 'tow' then reqType = 'tow_impound' end
    if reqType == 'mecanico' then reqType = 'mechanic' end
    if reqType == 'reparto' then reqType = 'delivery' end
    if reqType == 'noticias' or reqType == 'weazel' then reqType = 'news' end

    if reqType == '' then
        local tpls = (jobCfg.templates and #jobCfg.templates > 0) and jobCfg.templates or { 'mechanic', 'tow_impound', 'taxi', 'delivery', 'news' }
        reqType = tpls[math.random(1, #tpls)]
    end

    local ok = false
    if reqType == 'tow_impound' then ok = NX.Tow.CreateOffer(targetId, jobCfg)
    elseif reqType == 'mechanic' then ok = Missions.CreateMechanicOffer(targetId, jobCfg)
    elseif reqType == 'taxi' then ok = NX.Taxi.OfferToDriver(targetId, jobCfg)
    elseif reqType == 'delivery' then ok = Missions.CreateDeliveryOffer(targetId, jobCfg)
    elseif reqType == 'news' then ok = Missions.CreateNewsOffer(targetId, jobCfg) end

    if ok then
        NX.Server.Audit(src, 'force_mission', ('ID %d -> %s'):format(targetId, reqType), {})
        if src > 0 then
            TriggerClientEvent('nx_dynamicjobs:client:notify', src, ('Misión (%s) enviada al jugador ID %d.'):format(reqType, targetId), 'success')
        end
    else
        if src > 0 then
            TriggerClientEvent('nx_dynamicjobs:client:notify', src, ('No hay puntos configurados para el tipo "%s" o el jugador ya tiene una oferta pendiente.'):format(reqType), 'error')
        end
    end
end, false)

CreateThread(function()
    local pruneTick = 0
    while true do
        Wait(10000)
        local now = os.time()
        if next(PendingOffers) ~= nil then
            for oid, o in pairs(PendingOffers) do
                if now > o.expiresAt then PendingOffers[oid] = nil end
            end
        end
        if next(Active) ~= nil then
            local toClose = nil
            for _, inst in pairs(Active) do
                if now >= inst.expiresAt then
                    toClose = toClose or {}
                    toClose[#toClose + 1] = { inst = inst, status = 'expired' }
                elseif NX.Config.Scheduler.OffDutyCancel then
                    local j = NX.Bridge.Framework and NX.Bridge.Framework.GetJob(inst.src)
                    if not j or not j.onduty or j.name ~= inst.jobName then
                        toClose = toClose or {}
                        toClose[#toClose + 1] = { inst = inst, status = 'cancelled' }
                    end
                end
            end
            if toClose then
                for i = 1, #toClose do closeMission(toClose[i].inst, toClose[i].status, nil) end
            end
        end
        -- Limpieza periódica de cooldowns expirados cada 60s (evita fuga de memoria)
        pruneTick = pruneTick + 1
        if pruneTick >= 6 then
            pruneTick = 0
            for ident, exp in pairs(Cooldowns) do
                if now >= exp then Cooldowns[ident] = nil end
            end
        end
    end
end)
