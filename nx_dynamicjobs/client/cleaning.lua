-- Limpieza Ultra-Interactiva Estilo Housing (0.00ms en reposo vía lib.points + Decals nativos CodeWalker/GTA V)
-- Soporta: Charcos y manchas reales (AddDecal / AddPetrolDecal), Props CodeWalker, Bolsa en mano -> Contenedor, Fregona, Escoba y Spray/Trapo.
NX = NX or {}
NX.ClientCleaning = {}

local Cleaning = NX.ClientCleaning

-- Nativos cacheados en locales para mínimo overhead en Lua VM
local DoesEntityExist = DoesEntityExist
local DeleteEntity = DeleteEntity
local CreateObjectNoOffset = CreateObjectNoOffset
local CreateObject = CreateObject
local SetEntityHeading = SetEntityHeading
local SetEntityCollision = SetEntityCollision
local PlaceObjectOnGroundProperly = PlaceObjectOnGroundProperly
local FreezeEntityPosition = FreezeEntityPosition
local SetModelAsNoLongerNeeded = SetModelAsNoLongerNeeded
local IsModelInCdimage = IsModelInCdimage
local HasModelLoaded = HasModelLoaded
local GetHashKey = GetHashKey
local GetEntityCoords = GetEntityCoords
local ClearPedTasks = ClearPedTasks
local AddDecal = AddDecal
local RemoveDecal = RemoveDecal
local GetGroundZFor_3dCoord = GetGroundZFor_3dCoord
local StartExpensiveSynchronousShapeTestLosProbe = StartExpensiveSynchronousShapeTestLosProbe
local StartShapeTestCapsule = StartShapeTestCapsule
local GetShapeTestResult = GetShapeTestResult
local GetShapeTestResultIncludingMaterial = GetShapeTestResultIncludingMaterial
local IsEntityAnObject = IsEntityAnObject
local IsEntityAVehicle = IsEntityAVehicle
local IsEntityAPed = IsEntityAPed
local math_abs = math.abs
local math_cos = math.cos
local math_sin = math.sin
local math_rad = math.rad

-- Hashes de materiales de cristal / ventana en GTA V para priorizar ventanas reales automáticamente
local GLASS_MATERIALS = {
    [244521486]   = true, -- GLASS
    [1500272081]  = true, -- GLASS_SHOOT_THROUGH
    [1069103860]  = true, -- GLASS_BULLETPROOF
    [-1942898710] = true, -- GLASS_OPAQUE
    [-1417484534] = true, -- PERSPEX
}

local BusinessZones = {}   -- [bizId] = lib.point
local ActiveBizZones = {}  -- [bizId] = true si el jugador está dentro del radio de 45m
local PropsByBiz = {}      -- [bizId] = { [propId] = propData }
local PropToBiz = {}       -- [propId] = bizId
local SpawnedObjects = {}  -- [propId] = entity
local SpawnedDecals = {}   -- [propId] = decalHandle
local SpawnedZones = {}    -- [propId] = ox_target sphereZone id
local SpawnedBins = {}     -- [bizId] = entity
local SceneVersion = 0
local HandBagProp = nil
local CarryingBag = { active = false, count = 0, max = 3, bizId = 0 }

-- Lookup O(1) sobre el job cacheado en cliente (0.00ms en canInteract de ox_target, sin exports por frame)
local function hasJobAccess(requiredJob)
    if not requiredJob or requiredJob == '' then return true end
    local j = NX.Client.Job
    return j ~= nil and j.name == requiredJob
end

-- Verifica con láser interno (raycast + cápsula) que existe suelo sólido en el mapeado/MLO
-- y que NO hay ningún objeto/mueble/vehículo bloqueando el punto antes de colocar el prop/charco.
local FLOOR_OFFSETS = {
    { 0.0, 0.0 },
    { 0.70, 0.0 },
    { -0.70, 0.0 },
    { 0.0, 0.70 },
    { 0.0, -0.70 },
}

local function checkFloorPoint(x, y, z, ped)
    -- 1. Láser vertical hacia abajo (mundo + objetos + vehículos + peds)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x, y, z + 1.15, x, y, z - 3.0, 1 + 2 + 4 + 8 + 16, ped, 4)
    local _, hit, endCoords, surfaceNormal, entityHit = GetShapeTestResult(ray)
    if hit ~= 1 or not endCoords or not surfaceNormal then
        return false, x, y, z
    end
    -- Debe ser suelo plano (no una pared ni pendiente extrema)
    if (surfaceNormal.z or 0.0) < 0.65 then
        return false, x, y, z
    end
    -- Si golpea un objeto/mueble/vehículo/NPC encima del suelo, descartar para evitar bugs
    if entityHit and entityHit ~= 0 and (IsEntityAnObject(entityHit) or IsEntityAVehicle(entityHit) or IsEntityAPed(entityHit)) then
        return false, x, y, z
    end
    -- 2. Comprobación de volumen libre (cápsula 0.30m) justo encima del suelo para evitar props dentro de mesas/sillas
    local cap = StartShapeTestCapsule(endCoords.x, endCoords.y, endCoords.z + 0.38, endCoords.x, endCoords.y, endCoords.z + 0.12, 0.28, 2 + 4 + 8 + 16, ped, 4)
    local _, cHit, _, _, cEnt = GetShapeTestResult(cap)
    if cHit == 1 and cEnt and cEnt ~= 0 and (IsEntityAnObject(cEnt) or IsEntityAVehicle(cEnt) or IsEntityAPed(cEnt)) then
        return false, x, y, z
    end
    return true, endCoords.x, endCoords.y, endCoords.z
end

local function verifyFloorSpot(x, y, z, skipOffsets)
    local ped = cache and cache.ped or PlayerPedId()
    local maxIdx = skipOffsets and 1 or #FLOOR_OFFSETS
    for i = 1, maxIdx do
        local off = FLOOR_OFFSETS[i]
        local ok, fx, fy, fz = checkFloorPoint(x + off[1], y + off[2], z, ped)
        if ok then
            return true, fx, fy, fz
        end
    end
    -- Fallback clásico de mapa exterior solo si GetGroundZ detecta suelo sin objetos
    local found, gz = GetGroundZFor_3dCoord(x, y, z + 1.0, false)
    if found and gz and math_abs(gz - z) <= 3.0 then
        local cap = StartShapeTestCapsule(x, y, gz + 0.38, x, y, gz + 0.12, 0.28, 2 + 4 + 8 + 16, ped, 4)
        local _, cHit, _, _, cEnt = GetShapeTestResult(cap)
        if cHit ~= 1 or not cEnt or cEnt == 0 then
            return true, x, y, gz
        end
    end
    return false, x, y, z
end

-- Auto-detección de paredes, ventanas/cristales y barras en 8 direcciones (0.00ms tras spawnear)
local function autoDetectWallOrWindow(x, y, z, heading, preferGlass)
    local ped = cache and cache.ped or PlayerPedId()

    -- Primero obtener altura real del suelo en este punto del interior/exterior
    local baseZ = z
    local downRay = StartExpensiveSynchronousShapeTestLosProbe(x, y, z + 1.2, x, y, z - 3.0, 1 + 16, ped, 4)
    local _, dHit, dCoords = GetShapeTestResult(downRay)
    if dHit == 1 and dCoords then
        baseZ = dCoords.z
    end

    local scanZ = baseZ + (preferGlass and 1.32 or 1.12)
    local baseRad = math_rad(heading or 0.0)
    local bestGlass, bestGlassDist = nil, 999.0
    local bestWall, bestWallDist = nil, 999.0

    for i = 0, 7 do
        local ang = baseRad + (i * (math.pi * 0.25))
        local dx, dy = -math_sin(ang), math_cos(ang)
        local ray = StartExpensiveSynchronousShapeTestLosProbe(
            x, y, scanZ,
            x + dx * 5.5, y + dy * 5.5, scanZ,
            1 + 16, ped, 4
        )
        local _, hit, endCoords, normal, materialHash, entHit = GetShapeTestResultIncludingMaterial(ray)
        if hit == 1 and endCoords and normal and math_abs(normal.z or 1.0) < 0.35 then
            if not entHit or entHit == 0 or (not IsEntityAPed(entHit) and not IsEntityAVehicle(entHit)) then
                local dist = #(vector2(endCoords.x, endCoords.y) - vector2(x, y))
                if dist >= 0.35 then
                    if preferGlass and GLASS_MATERIALS[materialHash] and dist < bestGlassDist then
                        bestGlassDist = dist
                        bestGlass = { x = endCoords.x, y = endCoords.y, z = endCoords.z, nx = normal.x, ny = normal.y, nz = normal.z }
                    elseif dist < bestWallDist then
                        bestWallDist = dist
                        bestWall = { x = endCoords.x, y = endCoords.y, z = endCoords.z, nx = normal.x, ny = normal.y, nz = normal.z }
                    end
                end
            end
        end
    end

    local chosen = bestGlass or bestWall
    if chosen then
        return true, chosen.x, chosen.y, chosen.z, chosen.nx, chosen.ny, chosen.nz
    end
    return false, x, y, baseZ, 0.0, 0.0, 1.0
end

local function removeHandBag()
    if HandBagProp and DoesEntityExist(HandBagProp) then
        DeleteEntity(HandBagProp)
    end
    HandBagProp = nil
    CarryingBag = { active = false, count = 0, max = 3, bizId = 0 }
end

local function equipHandBag(bizId, count, maxCount)
    CarryingBag = { active = true, count = count, max = maxCount, bizId = bizId }
    if HandBagProp and DoesEntityExist(HandBagProp) then return end

    local hash = `prop_cs_rub_binbag_01`
    lib.requestModel(hash, 3000)
    if not HasModelLoaded(hash) then return end

    local ped = cache and cache.ped or PlayerPedId()
    local coords = GetEntityCoords(ped)
    local obj = CreateObject(hash, coords.x, coords.y, coords.z, true, true, false)
    SetEntityCollision(obj, false, false)
    AttachEntityToEntity(obj, ped, GetPedBoneIndex(ped, 57005), 0.12, 0.0, -0.05, 220.0, 120.0, 0.0, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)
    HandBagProp = obj
end

local function deletePropVisuals(propId)
    local ent = SpawnedObjects[propId]
    if ent then
        if DoesEntityExist(ent) then
            pcall(exports.ox_target.removeLocalEntity, exports.ox_target, ent)
            DeleteEntity(ent)
        end
        SpawnedObjects[propId] = nil
    end

    local decal = SpawnedDecals[propId]
    if decal then
        if decal ~= 0 then RemoveDecal(decal) end
        SpawnedDecals[propId] = nil
    end

    local zid = SpawnedZones[propId]
    if zid then
        pcall(exports.ox_target.removeZone, exports.ox_target, zid)
        SpawnedZones[propId] = nil
    end
end

local function deleteBin(bizId)
    local ent = SpawnedBins[bizId]
    if ent then
        if DoesEntityExist(ent) then
            pcall(exports.ox_target.removeLocalEntity, exports.ox_target, ent)
            DeleteEntity(ent)
        end
        SpawnedBins[bizId] = nil
    end
end

function Cleaning.ClearAll()
    SceneVersion = SceneVersion + 1
    removeHandBag()
    for pid in pairs(SpawnedObjects) do deletePropVisuals(pid) end
    for pid in pairs(SpawnedDecals) do deletePropVisuals(pid) end
    for pid in pairs(SpawnedZones) do deletePropVisuals(pid) end
    for bid in pairs(SpawnedBins) do deleteBin(bid) end
    for _, pt in pairs(BusinessZones) do
        if pt and pt.remove then pcall(pt.remove, pt) end
    end
    BusinessZones = {}
    ActiveBizZones = {}
    PropsByBiz = {}
    PropToBiz = {}
    SpawnedObjects = {}
    SpawnedDecals = {}
    SpawnedZones = {}
    SpawnedBins = {}
end

-- Llamado al cambiar de trabajo/servicio sin destruir ni respawnear props (O(1))
function Cleaning.OnJobChanged()
    if not CarryingBag.active then return end
    local biz = nil
    for _, b in ipairs(NX.Client.State.businesses or {}) do
        if b.id == CarryingBag.bizId then biz = b break end
    end
    if not biz or not hasJobAccess(biz.job_name) then
        removeHandBag()
    end
end

local function dumpBagAtBin(biz)
    if NX.Client.Busy or not CarryingBag.active then return end
    NX.Client.Busy = true

    local done = lib.progressCircle({
        duration = 2600,
        label = ('Tirando bolsa al contenedor (%d/%d)...'):format(CarryingBag.count, CarryingBag.max),
        position = 'bottom',
        canCancel = true,
        disable = { move = true, car = true, combat = true },
        anim = { dict = 'missfbi4prepp1', clip = '_bag_throw_garbage_man', flag = 48 },
    })
    ClearPedTasks(cache and cache.ped or PlayerPedId())
    NX.Client.Busy = false
    if not done then return end

    local res = lib.callback.await('nx_dynamicjobs:server:dumpTrashBag', false, biz.id)
    if res and res.ok then
        removeHandBag()
        NX.Client.Notify(('Basura depositada (+$%d). Suciedad del local: %s%%'):format(res.cash or 0, tostring(res.dirt or 0)), 'success')
    else
        NX.Client.Notify((res and res.error) or 'Error al tirar la bolsa', 'error')
    end
end

local function interactCleanProp(prop)
    if NX.Client.Busy then return end
    NX.Client.Busy = true

    local start = lib.callback.await('nx_dynamicjobs:server:startCleanProp', false, prop.id)
    if not start or not start.ok then
        NX.Client.Busy = false
        if start and start.error == 'prop_missing' then
            Cleaning.RemoveProp(prop.id)
            NX.Client.Notify('Esa mancha o residuo ya fue limpiado.', 'inform')
        else
            NX.Client.Notify((start and start.error) or NX.L('cleaning_locked'), 'error')
        end
        return
    end

    local opts = {
        duration = start.duration or 4500,
        label = start.label or 'Limpiando...',
        position = 'bottom',
        canCancel = true,
        disable = { move = true, car = true, combat = true },
    }

    if start.category == 'floor' then
        -- Fregona real (prop_cs_mop_s si existe, si no prop_tool_broom) para charcos y manchas
        local mopHash = IsModelInCdimage(`prop_cs_mop_s`) and `prop_cs_mop_s` or `prop_tool_broom`
        opts.anim = { dict = 'anim@amb@drug_field_workers@rake@male_a@base', clip = 'base', flag = 1 }
        opts.prop = { model = mopHash, bone = 28422, pos = vec3(-0.01, 0.04, -0.03), rot = vec3(0.0, 0.0, 0.0) }
    elseif start.category == 'sweep' then
        opts.anim = { dict = 'anim@amb@drug_field_workers@rake@male_a@base', clip = 'base', flag = 1 }
        opts.prop = { model = `prop_tool_broom`, bone = 28422, pos = vec3(-0.01, 0.04, -0.03), rot = vec3(0.0, 0.0, 0.0) }
    elseif start.category == 'trash' then
        opts.anim = { dict = 'random@domestic', clip = 'pickup_low', flag = 0 }
    else
        -- Ventanas, cristales, barras y mesas con trapo
        opts.anim = { dict = 'amb@world_human_maid_clean@base', clip = 'base', flag = 49 }
        opts.prop = { model = `prop_rag_01`, bone = 28422, pos = vec3(0.0, 0.0, 0.0), rot = vec3(0.0, 0.0, 0.0) }
    end

    local done = lib.progressCircle(opts)
    ClearPedTasks(cache and cache.ped or PlayerPedId())
    NX.Client.Busy = false

    if not done then
        TriggerServerEvent('nx_dynamicjobs:server:cancelCleanProp', prop.id)
        NX.Client.Notify(NX.L('cleaning_cancelled'), 'inform')
        return
    end

    local fin = lib.callback.await('nx_dynamicjobs:server:finishCleanProp', false, prop.id)
    if fin and fin.ok then
        Cleaning.RemoveProp(prop.id)
        if fin.carryBag then
            equipHandBag(prop.businessId, fin.bagCount or 1, fin.bagMax or 3)
            if (fin.bagCount or 1) >= (fin.bagMax or 3) then
                NX.Client.Notify(('Bolsa llena (%d/%d). Ve al contenedor del local para tirarla y cobrar.'):format(fin.bagCount, fin.bagMax), 'success')
            else
                NX.Client.Notify(('Bolsa de basura (%d/%d). Recoge más basura o tírala al contenedor.'):format(fin.bagCount, fin.bagMax), 'inform')
            end
        else
            NX.Client.Notify(NX.L('cleaning_done', fin.cash or 0, tostring(fin.dirt or 0)), 'success')
        end
    else
        NX.Client.Notify((fin and fin.error) or 'Error al limpiar', 'error')
    end
end

-- Spawnea un único prop / decal / zona de limpieza con verificación anti-obstáculos y manchas en ventanas/paredes
local function spawnSingleProp(prop)
    if not prop or SpawnedZones[prop.id] or SpawnedObjects[prop.id] or SpawnedDecals[prop.id] then return end

    local decalCfg = prop.decal

    -- A) VENTANAS, CRISTALES, PAREDES Y BARRAS (auto-detección de pared/cristal + proyección de mancha real)
    if prop.category == 'window' or prop.category == 'surface' or (prop.noProp and not prop.model) then
        local px, py, pz = prop.x, prop.y, prop.z
        local nx, ny, nz = 0.0, 0.0, 1.0
        local foundSurface = false

        if type(prop.normal) == 'table' then
            nx = tonumber(prop.normal.x) or 0.0
            ny = tonumber(prop.normal.y) or 0.0
            nz = tonumber(prop.normal.z) or 1.0
            foundSurface = true
        else
            foundSurface, px, py, pz, nx, ny, nz = autoDetectWallOrWindow(prop.x, prop.y, prop.z, prop.heading, prop.category == 'window')
        end

        -- Si es una zona abierta sin paredes/ventanas en 5.5m, convertir automáticamente en mancha/charco de suelo verificado
        if not foundSurface then
            local floorOk, fx, fy, fz = verifyFloorSpot(prop.x, prop.y, prop.z, false)
            if not floorOk then return end
            px, py, pz, nx, ny, nz = fx, fy, fz, 0.0, 0.0, 1.0
        end

        local isVertical = math_abs(nz) < 0.65
        if type(decalCfg) == 'table' and decalCfg.decalType then
            local sx, sy, sz = 0.0, 0.0, 1.0
            if not isVertical then
                local rad = math_rad(prop.heading or 0.0)
                sx, sy, sz = math_cos(rad), math_sin(rad), 0.0
            end
            local handle = AddDecal(
                decalCfg.decalType,
                px + nx * 0.03, py + ny * 0.03, pz + nz * 0.03,
                -nx, -ny, -nz,
                sx, sy, sz,
                decalCfg.width or 0.95, decalCfg.height or 0.95,
                decalCfg.r or 1.0, decalCfg.g or 1.0, decalCfg.b or 1.0,
                decalCfg.alpha or 0.80,
                -1.0,  -- Permanente hasta limpiar
                false, false, false
            )
            if handle and handle ~= 0 then
                SpawnedDecals[prop.id] = handle
            end
        end

        -- Colocar la zona ox_target ligeramente separada hacia fuera de la pared/cristal para apuntar cómodo con ALT
        local zOffset = isVertical and 0.30 or 0.05
        SpawnedZones[prop.id] = exports.ox_target:addSphereZone({
            coords = vector3(px + nx * zOffset, py + ny * zOffset, pz + nz * zOffset),
            radius = 1.25,
            debug = NX.Config.Debug,
            options = {
                {
                    name = 'nx_clean_zone_' .. tostring(prop.id),
                    label = prop.targetLabel or (prop.category == 'window' and 'Limpiar mancha en ventana / cristal' or 'Limpiar mancha en pared / barra'),
                    icon = prop.icon or 'fa-solid fa-spray-can-sparkles',
                    distance = 2.6,
                    canInteract = function() return hasJobAccess(prop.jobName) end,
                    onSelect = function() interactCleanProp(prop) end,
                },
            },
        })
        return
    end

    -- B) SUELO (CHARCOS, MANCHAS, POLVO Y BASURA): Verificar suelo real y ausencia de objetos antes de colocar
    local floorOk, sx, sy, floorZ = verifyFloorSpot(prop.x, prop.y, prop.z, prop.verified == true)
    if not floorOk then
        -- Si no se detecta suelo (mapeado sin colisión) o hay un objeto/mueble encima, evitar spawnear prop bugueado
        return
    end

    -- 1. Proyección de charco / mancha orgánica nativa de GTA V (AddDecal 9000-9005 / 1020 / 1040 / 1050)
    if type(decalCfg) == 'table' and decalCfg.decalType then
        local rad = math_rad(prop.heading or 0.0)
        local handle = AddDecal(
            decalCfg.decalType,
            sx, sy, floorZ + 0.02,
            0.0, 0.0, -1.0,
            math_cos(rad), math_sin(rad), 0.0,
            decalCfg.width or 1.65, decalCfg.height or 1.65,
            decalCfg.r or 1.0, decalCfg.g or 1.0, decalCfg.b or 1.0,
            decalCfg.alpha or 0.90,
            -1.0,  -- Permanente hasta RemoveDecal
            true,  -- isLongRange
            false, -- isDynamic
            false  -- useComplexColn
        )
        if handle and handle ~= 0 then
            SpawnedDecals[prop.id] = handle
        end
    end

    -- 2. Prop CodeWalker (principal o acompañante del derrame, ej. vaso caído junto al charco de café)
    if prop.model and prop.model ~= '' then
        local hash = GetHashKey(prop.model)
        if IsModelInCdimage(hash) then
            lib.requestModel(hash, 2500)
            if HasModelLoaded(hash) then
                local ox, oy = sx, sy
                if decalCfg then
                    local rad = math_rad(prop.heading or 0.0)
                    ox = ox + math_cos(rad) * 0.35
                    oy = oy + math_sin(rad) * 0.35
                end
                local obj = CreateObjectNoOffset(hash, ox, oy, floorZ, false, false, false)
                if DoesEntityExist(obj) then
                    SetEntityHeading(obj, prop.heading or 0.0)
                    PlaceObjectOnGroundProperly(obj)
                    SetEntityCollision(obj, false, false)
                    FreezeEntityPosition(obj, true)
                    SpawnedObjects[prop.id] = obj
                end
                SetModelAsNoLongerNeeded(hash)
            end
        end
    end

    -- 3. Zona ox_target ligera sobre el charco/mancha/prop
    local targetLbl = prop.targetLabel or (prop.category == 'sweep' and 'Barrer suciedad del suelo' or (prop.category == 'floor' and 'Fregar mancha del suelo' or 'Recoger basura'))
    local objCoords = (not decalCfg and SpawnedObjects[prop.id] and DoesEntityExist(SpawnedObjects[prop.id]))
        and GetEntityCoords(SpawnedObjects[prop.id])
        or vector3(sx, sy, floorZ + 0.05)

    SpawnedZones[prop.id] = exports.ox_target:addSphereZone({
        coords = objCoords,
        radius = decalCfg and 1.25 or 1.10,
        debug = NX.Config.Debug,
        options = {
            {
                name = 'nx_clean_prop_' .. tostring(prop.id),
                label = targetLbl,
                icon = prop.icon or (prop.category == 'floor' and 'fa-solid fa-soap' or 'fa-solid fa-broom'),
                distance = 2.8,
                canInteract = function() return hasJobAccess(prop.jobName) end,
                onSelect = function() interactCleanProp(prop) end,
            },
        },
    })
end

local function spawnBusinessScene(biz)
    ActiveBizZones[biz.id] = true

    -- 1. Contenedor o papelera del establecimiento
    if (math_abs(biz.bin_x or 0) > 0.1 or math_abs(biz.bin_y or 0) > 0.1) and not SpawnedBins[biz.id] then
        local modelName = (biz.bin_model and biz.bin_model ~= '') and biz.bin_model or 'prop_dumpster_01a'
        local bHash = GetHashKey(modelName)
        if not IsModelInCdimage(bHash) then bHash = `prop_dumpster_01a` end
        lib.requestModel(bHash, 2500)
        if HasModelLoaded(bHash) then
            local bin = CreateObjectNoOffset(bHash, biz.bin_x, biz.bin_y, biz.bin_z, false, false, false)
            if DoesEntityExist(bin) then
                SetEntityHeading(bin, biz.bin_h or 0.0)
                PlaceObjectOnGroundProperly(bin)
                FreezeEntityPosition(bin, true)
                SpawnedBins[biz.id] = bin

                local isSmallBin = modelName ~= 'prop_dumpster_01a'
                exports.ox_target:addLocalEntity(bin, {
                    {
                        name = 'nx_bin_dump_' .. tostring(biz.id),
                        label = isSmallBin and 'Tirar bolsa a la papelera' or 'Tirar bolsa al contenedor',
                        icon = isSmallBin and 'fa-solid fa-trash-can' or 'fa-solid fa-dumpster',
                        distance = 3.0,
                        canInteract = function()
                            return CarryingBag.active and hasJobAccess(biz.job_name)
                        end,
                        onSelect = function() dumpBagAtBin(biz) end,
                    },
                })
            end
            SetModelAsNoLongerNeeded(bHash)
        end
    end

    -- 2. Props y decals de suciedad indexados solo para este local (spawneo progresivo sin tirones de FPS)
    local bucket = PropsByBiz[biz.id]
    if bucket then
        local myVer = SceneVersion
        CreateThread(function()
            local n = 0
            for _, prop in pairs(bucket) do
                if myVer ~= SceneVersion or not ActiveBizZones[biz.id] then break end
                spawnSingleProp(prop)
                n = n + 1
                if n % 3 == 0 then Wait(0) end
            end
        end)
    end
end

local function despawnBusinessScene(bizId)
    ActiveBizZones[bizId] = nil
    deleteBin(bizId)
    local bucket = PropsByBiz[bizId]
    if bucket then
        for pid in pairs(bucket) do
            deletePropVisuals(pid)
        end
    end
end

-- Eliminación diferencial O(1) cuando cualquier jugador limpia un prop/charco (sin Rebuild!)
function Cleaning.RemoveProp(propId)
    propId = tonumber(propId) or 0
    deletePropVisuals(propId)
    local bizId = PropToBiz[propId]
    if bizId and PropsByBiz[bizId] then
        PropsByBiz[bizId][propId] = nil
    end
    PropToBiz[propId] = nil
end

-- Sincronización diferencial de un solo local (solo añade/elimina diferencias sin tocar zonas ni contenedores)
function Cleaning.SyncBusinessDirt(bizId, dirtLevel, propList)
    bizId = tonumber(bizId) or 0
    if bizId <= 0 then return end

    for _, b in ipairs(NX.Client.State.businesses or {}) do
        if b.id == bizId then
            b.dirt_level = dirtLevel
            break
        end
    end

    local oldBucket = PropsByBiz[bizId] or {}
    local newBucket = {}
    for _, prop in ipairs(propList or {}) do
        newBucket[prop.id] = prop
        PropToBiz[prop.id] = bizId
    end

    -- Quitar props que ya no existen en el servidor
    for pid in pairs(oldBucket) do
        if not newBucket[pid] then
            deletePropVisuals(pid)
            PropToBiz[pid] = nil
        end
    end

    PropsByBiz[bizId] = newBucket

    -- Si el jugador está dentro del radio del local, spawnear solo los nuevos
    if ActiveBizZones[bizId] then
        for pid, prop in pairs(newBucket) do
            if not oldBucket[pid] then
                spawnSingleProp(prop)
            end
        end
    end
end

function Cleaning.Rebuild()
    SceneVersion = SceneVersion + 1
    Cleaning.OnJobChanged()

    for pid in pairs(SpawnedObjects) do deletePropVisuals(pid) end
    for pid in pairs(SpawnedDecals) do deletePropVisuals(pid) end
    for pid in pairs(SpawnedZones) do deletePropVisuals(pid) end
    for bid in pairs(SpawnedBins) do deleteBin(bid) end
    for _, pt in pairs(BusinessZones) do
        if pt and pt.remove then pcall(pt.remove, pt) end
    end
    BusinessZones = {}
    ActiveBizZones = {}
    PropsByBiz = {}
    PropToBiz = {}

    for _, prop in ipairs(NX.Client.State.dirtProps or {}) do
        PropsByBiz[prop.businessId] = PropsByBiz[prop.businessId] or {}
        PropsByBiz[prop.businessId][prop.id] = prop
        PropToBiz[prop.id] = prop.businessId
    end

    for _, biz in ipairs(NX.Client.State.businesses or {}) do
        if biz.enabled and biz.cleaning_enabled then
            local center = vector3(biz.center_x or 0, biz.center_y or 0, biz.center_z or 0)
            BusinessZones[biz.id] = lib.points.new({
                coords = center,
                distance = 45.0,
                onEnter = function() spawnBusinessScene(biz) end,
                onExit = function() despawnBusinessScene(biz.id) end,
            })
        end
    end
end

-- Eventos diferenciales ultraligeros (evitan re-sincronizar todo el servidor en cada limpieza)
RegisterNetEvent('nx_dynamicjobs:client:removeDirtProp', function(propId)
    Cleaning.RemoveProp(propId)
end)

RegisterNetEvent('nx_dynamicjobs:client:syncBusinessDirt', function(bizId, dirtLevel, propList)
    Cleaning.SyncBusinessDirt(bizId, dirtLevel, propList)
end)
