-- Motor de Limpieza Ultra-Interactiva Estilo Housing (Bolsa en mano + Contenedor + Manchas + Superficies)
NX = NX or {}
NX.Cleaning = {}

local Cleaning = NX.Cleaning
local U = NX.Utils

local NextPropId = 1
local PropsByBusiness = {} -- [bizId] = { [propId] = prop }
local PropsById = {}       -- [propId] = prop
local PlayerBags = {}      -- [src] = { businessId = number, count = number, max = 3 }

local BAG_CAPACITY = 3

local function pickDirtCategoryAndModel(forcedCat)
    local catKey = forcedCat
    if not catKey then
        -- Distribución automática completa (sin necesidad de marcar puntos manuales):
        -- 36% charcos y manchas en suelo, 24% barrer restos CodeWalker, 16% basura para bolsa,
        -- 12% manchas en paredes/barras (auto-detectadas), 12% manchas en ventanas/cristales (auto-detectadas)
        local roll = math.random(1, 100)
        if roll <= 36 then catKey = 'floor'
        elseif roll <= 60 then catKey = 'sweep'
        elseif roll <= 76 then catKey = 'trash'
        elseif roll <= 88 then catKey = 'surface'
        else catKey = 'window' end
    end
    local cat = NX.DirtProps[catKey] or NX.DirtProps.sweep
    local decal = nil
    local model = ''
    local targetLabel = cat.targetLabel

    if cat.decals and #cat.decals > 0 then
        local d = cat.decals[math.random(1, #cat.decals)]
        decal = {
            id = d.id,
            decalType = d.decalType,
            width = d.width,
            height = d.height,
            r = d.r, g = d.g, b = d.b, alpha = d.alpha,
        }
        targetLabel = d.targetLabel or targetLabel
        model = d.companionProp or ''
    elseif cat.models and #cat.models > 0 then
        model = cat.models[math.random(1, #cat.models)]
    end

    return catKey, model, cat, decal, targetLabel
end

local function serializeProp(prop)
    return {
        id = prop.id, businessId = prop.businessId, jobName = prop.jobName,
        category = prop.category, model = prop.model, decal = prop.decal,
        noProp = prop.noProp == true, targetLabel = prop.targetLabel,
        icon = prop.icon, duration = prop.duration,
        x = prop.x, y = prop.y, z = prop.z, heading = prop.heading,
        normal = prop.normal,
        verified = prop.verified == true,
    }
end

local function targetPropCountForBusiness(biz)
    if not biz.enabled or not biz.cleaning_enabled then return 0 end
    local info = U.GetDirtInfo(biz.dirt_level)
    local maxP = U.ClampInt(biz.max_props or 10, 1, NX.Config.Cleaning.MaxPropsPerBusiness)
    if biz.dirt_level <= 2 then return 0 end
    return math.max(1, math.floor((info.propRatio or 0.25) * maxP + 0.5))
end

function Cleaning.SyncPropsForBusiness(biz)
    PropsByBusiness[biz.id] = PropsByBusiness[biz.id] or {}
    local bucket = PropsByBusiness[biz.id]
    local target = targetPropCountForBusiness(biz)
    local current = U.TableCount(bucket)

    if current > target then
        for pid, prop in pairs(bucket) do
            if current <= target then break end
            if not prop.lockedBy then
                bucket[pid] = nil
                PropsById[pid] = nil
                current = current - 1
            end
        end
    elseif current < target then
        local windowPts = NX.Server.GetPointsByType('cleaning_window', nil, biz.id)
        local surfacePts = NX.Server.GetPointsByType('cleaning_surface', nil, biz.id)
        local floorPts = NX.Server.GetPointsByType('cleaning_floor', nil, biz.id)
        local attempts = target - current
        for _ = 1, attempts do
            local coords = nil
            local forcedCat = nil
            local surfNormal = nil
            local isVerified = false
            local rollPt = math.random(1, 100)
            if #windowPts > 0 and rollPt <= 25 then
                local wp = windowPts[math.random(1, #windowPts)]
                coords = { x = wp.x, y = wp.y, z = wp.z, heading = wp.heading }
                surfNormal = wp.meta and wp.meta.normal or nil
                forcedCat = 'window'
                isVerified = true
            elseif #surfacePts > 0 and rollPt <= 48 then
                local fp = surfacePts[math.random(1, #surfacePts)]
                coords = { x = fp.x, y = fp.y, z = fp.z, heading = fp.heading }
                surfNormal = fp.meta and fp.meta.normal or nil
                forcedCat = 'surface'
                isVerified = true
            elseif #floorPts > 0 and (rollPt <= 85 or type(biz.polygon) ~= 'table' or #biz.polygon < 3) then
                local fl = floorPts[math.random(1, #floorPts)]
                coords = { x = fl.x, y = fl.y, z = fl.z, heading = fl.heading }
                isVerified = true
            elseif type(biz.polygon) == 'table' and #biz.polygon >= 3 then
                coords = U.RandomPointInPolygon(biz.polygon, biz.center_z)
            else
                local ang = math.random() * math.pi * 2
                local dist = 1.5 + math.random() * 6.0
                coords = {
                    x = math.floor((biz.center_x + math.cos(ang) * dist) * 100) / 100,
                    y = math.floor((biz.center_y + math.sin(ang) * dist) * 100) / 100,
                    z = biz.center_z,
                    heading = math.random(0, 359) + 0.0,
                }
            end

            if coords then
                local catKey, model, cat, decal, targetLabel = pickDirtCategoryAndModel(forcedCat)
                local pid = NextPropId
                NextPropId = NextPropId + 1
                local entry = {
                    id = pid,
                    businessId = biz.id,
                    jobName = biz.job_name,
                    category = catKey,
                    model = model,
                    decal = decal,
                    noProp = cat.noProp == true,
                    targetLabel = targetLabel or cat.targetLabel,
                    icon = cat.icon,
                    duration = cat.duration,
                    scenario = cat.scenario,
                    anim = cat.anim,
                    x = coords.x, y = coords.y, z = coords.z, heading = coords.heading or 0.0,
                    normal = surfNormal,
                    verified = isVerified,
                    lockedBy = nil, lockedUntil = 0,
                }
                bucket[pid] = entry
                PropsById[pid] = entry
            end
        end
    end
end

function Cleaning.RebuildProps()
    PropsByBusiness = {}
    PropsById = {}
    for _, biz in ipairs(NX.Cache.businesses) do
        Cleaning.SyncPropsForBusiness(biz)
    end
end

-- Sincronización segura al recargar caché (NO borra ni regenera IDs de props existentes)
function Cleaning.SyncAllBusinesses()
    local validBiz = {}
    for _, biz in ipairs(NX.Cache.businesses) do
        validBiz[biz.id] = true
        Cleaning.SyncPropsForBusiness(biz)
    end
    for bizId, bucket in pairs(PropsByBusiness) do
        if not validBiz[bizId] then
            for pid in pairs(bucket) do PropsById[pid] = nil end
            PropsByBusiness[bizId] = nil
        end
    end
end

function Cleaning.GetPropsForBusiness(bizId)
    local list = {}
    for _, prop in pairs(PropsByBusiness[bizId] or {}) do
        list[#list + 1] = serializeProp(prop)
    end
    return list
end

function Cleaning.GetAllProps()
    local list = {}
    for _, prop in pairs(PropsById) do
        list[#list + 1] = serializeProp(prop)
    end
    return list
end

function Cleaning.ReleasePlayerLocks(src)
    PlayerBags[src] = nil
    for _, prop in pairs(PropsById) do
        if prop.lockedBy == src then prop.lockedBy = nil prop.lockedUntil = 0 end
    end
end

lib.callback.register('nx_dynamicjobs:server:startCleanProp', function(src, propId)
    if not NX.Server.RateLimit(src, 'clean_start', 500) then
        return { ok = false, error = NX.L('rate_limited') }
    end
    local prop = PropsById[tonumber(propId) or 0]
    if not prop then return { ok = false, error = 'prop_missing' } end

    local biz = NX.Cache.businessesById[prop.businessId]
    if not biz or not biz.enabled or not biz.cleaning_enabled then return { ok = false, error = 'disabled' } end

    local job = NX.Bridge.Framework and NX.Bridge.Framework.GetJob(src)
    if not job then return { ok = false, error = 'wrong_job' } end
    if biz.job_name ~= '' and biz.job_name ~= job.name then return { ok = false, error = 'wrong_job' } end
    if not NX.Server.ValidateDistance(src, prop, 5.5) then return { ok = false, error = NX.L('too_far') } end

    -- Si es basura y el local tiene contenedor, comprobar si la bolsa de ESTE local ya está llena
    local hasBin = (math.abs(biz.bin_x or 0) > 0.1 or math.abs(biz.bin_y or 0) > 0.1)
    if prop.category == 'trash' and hasBin then
        local bag = PlayerBags[src]
        if bag and bag.businessId ~= biz.id then
            PlayerBags[src] = nil
            bag = nil
        end
        if bag and bag.count >= BAG_CAPACITY then
            return { ok = false, error = ('Tu bolsa está llena (%d/%d). Tírala al contenedor del local.'):format(bag.count, BAG_CAPACITY) }
        end
    end

    if prop.lockedBy and prop.lockedBy ~= src and os.time() < prop.lockedUntil then
        return { ok = false, error = NX.L('cleaning_locked') }
    end

    prop.lockedBy = src
    prop.lockedUntil = os.time() + (NX.Config.Cleaning.LockTimeoutSeconds or 45)
    return {
        ok = true,
        category = prop.category,
        duration = prop.duration,
        label = prop.targetLabel,
        scenario = prop.scenario,
        anim = prop.anim,
    }
end)

RegisterNetEvent('nx_dynamicjobs:server:cancelCleanProp', function(propId)
    local src = source
    local prop = PropsById[tonumber(propId) or 0]
    if prop and prop.lockedBy == src then prop.lockedBy = nil prop.lockedUntil = 0 end
end)

lib.callback.register('nx_dynamicjobs:server:finishCleanProp', function(src, propId)
    if not NX.Server.RateLimit(src, 'clean_finish', 500) then return { ok = false, error = NX.L('rate_limited') } end
    propId = tonumber(propId) or 0
    local prop = PropsById[propId]
    if not prop or prop.lockedBy ~= src then return { ok = false, error = 'no_lock' } end

    local biz = NX.Cache.businessesById[prop.businessId]
    if not biz then return { ok = false, error = 'biz_missing' } end

    if PropsByBusiness[biz.id] then PropsByBusiness[biz.id][propId] = nil end
    PropsById[propId] = nil

    local hasBin = (math.abs(biz.bin_x or 0) > 0.1 or math.abs(biz.bin_y or 0) > 0.1)

    -- Paso 1 para basura: añadir a la bolsa en la mano hasta tirarla al contenedor
    if prop.category == 'trash' and hasBin then
        local bag = PlayerBags[src]
        if not bag or bag.businessId ~= biz.id then
            bag = { businessId = biz.id, count = 0, max = BAG_CAPACITY }
            PlayerBags[src] = bag
        end
        bag.count = math.min(BAG_CAPACITY, bag.count + 1)
        TriggerClientEvent('nx_dynamicjobs:client:removeDirtProp', -1, propId)
        return {
            ok = true,
            carryBag = true,
            bagCount = bag.count,
            bagMax = BAG_CAPACITY,
        }
    end

    -- Manchas del suelo / charcos / paredes / o locales sin contenedor: pago y limpieza directa
    local nextDirt = math.max(0.0, math.floor((biz.dirt_level - (biz.clean_per_prop or 12.0)) * 10) / 10)
    biz.dirt_level = nextDirt
    biz.dirt_info = U.GetDirtInfo(nextDirt)
    biz.last_dirt_update = os.time()
    NX.DB.UpdateBusinessDirt(biz.id, nextDirt, biz.last_dirt_update)

    local payCash = tonumber(biz.reward_cash) or 0
    local granted = payCash > 0
        and NX.Rewards.Grant(src, { cashMin = payCash, cashMax = payCash, societyMin = 15, societyMax = 30 }, biz.society_account, 0, 'nx_dynamicjobs:cleaning')
        or { cash = 0, bank = 0, society = 0 }
    if NX.Config.Discord and NX.Config.Discord.LogCleaning then
        local pName = (NX.Bridge.Framework and NX.Bridge.Framework.GetPlayerName(src)) or GetPlayerName(src) or 'Jugador'
        NX.Server.SendDiscordLog('Limpieza de Local', ('**%s** realizó `%s` en **%s**'):format(pName, tostring(prop.targetLabel or prop.category), biz.name), 2278750, {
            { name = 'Trabajo', value = tostring(biz.job_name), inline = true },
            { name = 'Suciedad restante', value = tostring(nextDirt) .. '%', inline = true },
            { name = 'Pago', value = ('$%d efectivo · $%d sociedad'):format(granted.cash or 0, granted.society or 0), inline = true },
        })
    end
    TriggerClientEvent('nx_dynamicjobs:client:removeDirtProp', -1, propId)
    return { ok = true, carryBag = false, dirt = nextDirt, cash = granted.cash }
end)

-- Paso 2: Tirar la bolsa de basura acumulada en el contenedor del local
lib.callback.register('nx_dynamicjobs:server:dumpTrashBag', function(src, bizId)
    if not NX.Server.RateLimit(src, 'dump_bag', 600) then return { ok = false, error = NX.L('rate_limited') } end
    local bag = PlayerBags[src]
    if not bag or bag.count <= 0 then return { ok = false, error = 'No llevas ninguna bolsa de basura.' } end

    local biz = NX.Cache.businessesById[tonumber(bizId) or bag.businessId]
    if not biz then return { ok = false, error = 'biz_missing' } end

    if not NX.Server.ValidateDistance(src, { x = biz.bin_x, y = biz.bin_y, z = biz.bin_z }, 6.0) then
        return { ok = false, error = NX.L('too_far') }
    end

    local count = bag.count
    PlayerBags[src] = nil

    local reduction = (biz.clean_per_prop or 12.0) * count
    local nextDirt = math.max(0.0, math.floor((biz.dirt_level - reduction) * 10) / 10)
    biz.dirt_level = nextDirt
    biz.dirt_info = U.GetDirtInfo(nextDirt)
    biz.last_dirt_update = os.time()
    NX.DB.UpdateBusinessDirt(biz.id, nextDirt, biz.last_dirt_update)

    local unitPay = tonumber(biz.reward_cash) or 0
    local totalCash = unitPay * count
    local granted = totalCash > 0
        and NX.Rewards.Grant(src, { cashMin = totalCash, cashMax = totalCash, societyMin = 20 * count, societyMax = 35 * count }, biz.society_account, 0, 'nx_dynamicjobs:trash_dump')
        or { cash = 0, bank = 0, society = 0 }
    if NX.Config.Discord and NX.Config.Discord.LogCleaning then
        local pName = (NX.Bridge.Framework and NX.Bridge.Framework.GetPlayerName(src)) or GetPlayerName(src) or 'Jugador'
        NX.Server.SendDiscordLog('Basura Depositada', ('**%s** tiró **%d** residuos al contenedor de **%s**'):format(pName, count, biz.name), 2278750, {
            { name = 'Trabajo', value = tostring(biz.job_name), inline = true },
            { name = 'Suciedad restante', value = tostring(nextDirt) .. '%', inline = true },
            { name = 'Pago', value = ('$%d efectivo · $%d sociedad'):format(granted.cash or 0, granted.society or 0), inline = true },
        })
    end
    return { ok = true, dirt = nextDirt, cash = granted.cash, dumped = count }
end)

function Cleaning.SetDirt(bizId, newDirt)
    local biz = NX.Cache.businessesById[bizId]
    if not biz then return false end
    biz.dirt_level = math.floor(U.Clamp(newDirt, 0, 100) * 10) / 10
    biz.dirt_info = U.GetDirtInfo(biz.dirt_level)
    biz.last_dirt_update = os.time()
    NX.DB.UpdateBusinessDirt(biz.id, biz.dirt_level, biz.last_dirt_update)
    Cleaning.SyncPropsForBusiness(biz)
    TriggerClientEvent('nx_dynamicjobs:client:syncBusinessDirt', -1, biz.id, biz.dirt_level, Cleaning.GetPropsForBusiness(biz.id))
    return true
end

CreateThread(function()
    while true do
        Wait((NX.Config.Cleaning.TickSeconds or 60) * 1000)
        if NX.Config.Cleaning.Enabled and #NX.Cache.businesses > 0 then
            local now = os.time()
            for _, biz in ipairs(NX.Cache.businesses) do
                if biz.enabled and biz.cleaning_enabled and biz.dirt_rate > 0 and biz.dirt_level < 100 then
                    local interval = math.max(30, tonumber(biz.dirt_interval) or 300)
                    local elapsed = now - (tonumber(biz.last_dirt_update) or now)
                    if elapsed >= interval then
                        local ticks = math.floor(elapsed / interval)
                        biz.dirt_level = math.min(100.0, math.floor((biz.dirt_level + (biz.dirt_rate * ticks)) * 10) / 10)
                        biz.dirt_info = U.GetDirtInfo(biz.dirt_level)
                        biz.last_dirt_update = now
                        NX.DB.UpdateBusinessDirt(biz.id, biz.dirt_level, now)
                        Cleaning.SyncPropsForBusiness(biz)
                        TriggerClientEvent('nx_dynamicjobs:client:syncBusinessDirt', -1, biz.id, biz.dirt_level, Cleaning.GetPropsForBusiness(biz.id))
                    end
                end
            end
        end
    end
end)
