-- Editor Visual In-Game Estilo Housing (Polígonos con líneas láser 3D + Raycast)
-- Solo consume 0.00ms en reposo; el bucle solo corre mientras el admin edita.
NX = NX or {}
NX.HousingEditor = {}

local Editor = NX.HousingEditor
local Active = false

local function rotToDir(rot)
    local z = math.rad(rot.z)
    local x = math.rad(rot.x)
    local num = math.abs(math.cos(x))
    return vector3(-math.sin(z) * num, math.cos(z) * num, math.sin(x))
end

local function raycastCam(dist)
    local camPos = GetGameplayCamCoord()
    local dir = rotToDir(GetGameplayCamRot(2))
    local dest = camPos + (dir * (dist or 65.0))
    -- flags = -1 (todas las colisiones incluidos interiores MLO) y options = 4 (sin ignorar paredes MLO)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(camPos.x, camPos.y, camPos.z, dest.x, dest.y, dest.z, -1, PlayerPedId(), 4)
    local _, hit, endCoords, surfaceNormal = GetShapeTestResult(ray)
    if hit == 1 then
        return endCoords, true, surfaceNormal
    end
    return camPos + (dir * 8.0), false, vector3(0.0, 0.0, 1.0)
end

local function drawCrosshair(hit, isWall)
    local r, g, b = 239, 68, 68
    if hit then
        if isWall then r, g, b = 34, 211, 238 else r, g, b = 255, 255, 255 end
    end
    DrawRect(0.5, 0.5, 0.008, 0.0022, r, g, b, 235)
    DrawRect(0.5, 0.5, 0.0014, 0.014, r, g, b, 235)
end

-- Proyecta un punto (ej. en una pared) hacia abajo para obtener la Z exacta del suelo interior o exterior
local function snapToFloor(x, y, z)
    local ray = StartExpensiveSynchronousShapeTestLosProbe(x, y, z + 0.5, x, y, z - 6.0, -1, PlayerPedId(), 4)
    local _, hit, endCoords = GetShapeTestResult(ray)
    if hit == 1 and endCoords then
        return endCoords.z
    end
    local f, gz = GetGroundZFor_3dCoord(x, y, z + 1.0, false)
    if f and gz and math.abs(gz - z) <= 4.0 then return gz end
    return z
end

local function drawWall(a, b, baseZ, height, r, g, bl, alpha)
    local aBot = vector3(a.x, a.y, baseZ)
    local bBot = vector3(b.x, b.y, baseZ)
    local aTop = vector3(a.x, a.y, baseZ + height)
    local bTop = vector3(b.x, b.y, baseZ + height)
    DrawPoly(aBot.x, aBot.y, aBot.z, bBot.x, bBot.y, bBot.z, bTop.x, bTop.y, bTop.z, r, g, bl, alpha)
    DrawPoly(aBot.x, aBot.y, aBot.z, bTop.x, bTop.y, bTop.z, aTop.x, aTop.y, aTop.z, r, g, bl, alpha)
    DrawPoly(bBot.x, bBot.y, bBot.z, aBot.x, aBot.y, aBot.z, aTop.x, aTop.y, aTop.z, r, g, bl, alpha)
    DrawPoly(bBot.x, bBot.y, bBot.z, aTop.x, aTop.y, aTop.z, bTop.x, bTop.y, bTop.z, r, g, bl, alpha)
end

-- Modo 1: Editor Normal Caminando (Sin Noclip, limpio para interiores y exteriores)
function Editor.StartPolygon(initialPoly, callback)
    if Active then return end
    Active = true
    SetNuiFocus(false, false)

    local points = {}
    if type(initialPoly) == 'table' then
        for _, p in ipairs(initialPoly) do
            points[#points + 1] = { x = tonumber(p.x) or 0, y = tonumber(p.y) or 0, z = tonumber(p.z) or 0 }
        end
    end

    local wallHeight = 2.8

    local function updateUI()
        lib.showTextUI(
            ('ZONA (%d esquinas)  |  [E]: Marcar donde apuntas  |  [F]: Marcar en tus pies  |  [BACKSPACE]: Deshacer  |  [ENTER]: Guardar  |  [ESC]: Cancelar'):format(#points),
            { position = 'top-center', icon = 'draw-polygon' }
        )
    end
    updateUI()

    CreateThread(function()
        while Active do
            Wait(0)
            local ped = PlayerPedId()
            local aim, hit, normal = raycastCam(40.0)
            local isWall = hit and math.abs(normal.z or 1.0) < 0.55
            drawCrosshair(hit, isWall)

            local targetZ = isWall and snapToFloor(aim.x, aim.y, aim.z) or aim.z
            local groundAim = vector3(aim.x, aim.y, targetZ)

            -- Marcador en el suelo donde apuntas
            DrawMarker(28, groundAim.x, groundAim.y, groundAim.z + 0.05, 0, 0, 0, 0, 0, 0, 0.2, 0.2, 0.2, 34, 211, 238, 225, false, false, 2, false, nil, nil, false)
            DrawLine(groundAim.x, groundAim.y, groundAim.z, groundAim.x, groundAim.y, groundAim.z + wallHeight, 34, 211, 238, 230)

            -- Altura base uniforme para paredes rectas
            local baseZ = groundAim.z
            if #points > 0 then
                baseZ = points[1].z
                for i = 2, #points do
                    if points[i].z < baseZ then baseZ = points[i].z end
                end
            end

            -- Dibujar perímetro cian/blanco limpio
            for i = 1, #points do
                local a = points[i]
                local b = points[(i % #points) + 1]
                DrawLine(a.x, a.y, baseZ, a.x, a.y, baseZ + wallHeight, 6, 182, 212, 245)
                DrawMarker(28, a.x, a.y, baseZ + 0.08, 0, 0, 0, 0, 0, 0, 0.16, 0.16, 0.16, 255, 255, 255, 235, false, false, 2, false, nil, nil, false)
                if #points >= 2 and (i < #points or #points >= 3) then
                    drawWall(a, b, baseZ, wallHeight, 6, 182, 212, 48)
                    DrawLine(a.x, a.y, baseZ + 0.1, b.x, b.y, baseZ + 0.1, 34, 211, 238, 240)
                    DrawLine(a.x, a.y, baseZ + wallHeight, b.x, b.y, baseZ + wallHeight, 255, 255, 255, 200)
                end
            end

            -- [E] Marcar esquina donde apuntas
            if IsControlJustPressed(0, 38) then
                points[#points + 1] = {
                    x = math.floor(groundAim.x * 100) / 100,
                    y = math.floor(groundAim.y * 100) / 100,
                    z = math.floor(groundAim.z * 100) / 100,
                }
                updateUI()
                NX.Client.Notify(('Esquina #%d marcada'):format(#points), 'inform')
            end

            -- [F] Marcar esquina exactamente en tus pies
            if IsControlJustPressed(0, 23) then
                local pPos = GetEntityCoords(ped)
                local fz = snapToFloor(pPos.x, pPos.y, pPos.z)
                points[#points + 1] = {
                    x = math.floor(pPos.x * 100) / 100,
                    y = math.floor(pPos.y * 100) / 100,
                    z = math.floor(fz * 100) / 100,
                }
                updateUI()
                NX.Client.Notify(('Esquina #%d marcada en tus pies'):format(#points), 'inform')
            end

            -- [BACKSPACE] Deshacer última esquina
            if IsControlJustPressed(0, 177) and #points > 0 then
                points[#points] = nil
                updateUI()
                NX.Client.Notify('Última esquina eliminada', 'inform')
            end

            -- [ENTER] Guardar polígono
            if IsControlJustPressed(0, 191) then
                if #points < 3 then
                    NX.Client.Notify(NX.L('housing_need_points'), 'error')
                else
                    Active = false
                    lib.hideTextUI()
                    NX.Client.Notify(NX.L('housing_saved'), 'success')
                    if callback then callback({ saved = true, polygon = points }) end
                    break
                end
            end

            -- [ESC] Cancelar
            if IsControlJustPressed(0, 200) or IsControlJustPressed(0, 322) then
                Active = false
                lib.hideTextUI()
                NX.Client.Notify(NX.L('housing_cancelled'), 'inform')
                if callback then callback({ saved = false }) end
                break
            end
        end
    end)
end

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    if Active then
        Active = false
        lib.hideTextUI()
    end
end)

-- Modo 2: Colocación rápida de un punto 3D con Raycast
function Editor.StartPoint(callback)
    if Active then return end
    Active = true
    SetNuiFocus(false, false)

    local heading = GetEntityHeading(PlayerPedId())
    lib.showTextUI(NX.L('point_help'), { position = 'top-center', icon = 'crosshairs' })

    CreateThread(function()
        while Active do
            Wait(0)
            local aim = raycastCam(28.0)
            if IsControlPressed(0, 44) then heading = (heading + 1.5) % 360.0 end
            if IsControlPressed(0, 20) then heading = (heading - 1.5) % 360.0 end

            DrawMarker(28, aim.x, aim.y, aim.z, 0, 0, 0, 0, 0, 0, 1.5, 1.5, 1.5, 59, 130, 246, 95, false, false, 2, false, nil, nil, false)
            DrawMarker(2, aim.x, aim.y, aim.z + 1.0, 0, 0, 0, 0, 0, heading, 0.5, 0.5, 0.5, 34, 197, 94, 220, true, false, 2, false, nil, nil, false)

            if IsControlJustPressed(0, 38) then
                Active = false
                lib.hideTextUI()
                if callback then
                    callback({
                        saved = true,
                        x = math.floor(aim.x * 100) / 100,
                        y = math.floor(aim.y * 100) / 100,
                        z = math.floor(aim.z * 100) / 100,
                        heading = math.floor(heading * 10) / 10,
                    })
                end
                break
            end
            if IsControlJustPressed(0, 177) or IsControlJustPressed(0, 202) then
                Active = false
                lib.hideTextUI()
                if callback then callback({ saved = false }) end
                break
            end
        end
    end)
end

-- Modo 3: Colocación 3D con vista previa fantasma, rotación y cambio entre Contenedor / Papelera
local BIN_MODELS = {
    { model = 'prop_dumpster_01a', label = 'Contenedor Grande' },
    { model = 'prop_bin_07a',      label = 'Papelera Normal' },
    { model = 'prop_cs_bin_01',    label = 'Papelera de Interior' },
}

function Editor.StartBinPlacer(initialModel, callback)
    if Active then return end
    Active = true
    SetNuiFocus(false, false)

    local idx = 1
    for i, m in ipairs(BIN_MODELS) do
        if m.model == initialModel then idx = i break end
    end

    local heading = GetEntityHeading(PlayerPedId())
    local ghost = nil

    local function spawnGhost(coords)
        if ghost and DoesEntityExist(ghost) then DeleteEntity(ghost) end
        ghost = nil
        local entry = BIN_MODELS[idx]
        local h = GetHashKey(entry.model)
        if not IsModelInCdimage(h) then return end
        lib.requestModel(h, 3000)
        if not HasModelLoaded(h) then return end
        local obj = CreateObjectNoOffset(h, coords.x, coords.y, coords.z, false, false, false)
        SetEntityAlpha(obj, 185, false)
        SetEntityCollision(obj, false, false)
        FreezeEntityPosition(obj, true)
        SetEntityHeading(obj, heading)
        PlaceObjectOnGroundProperly(obj)
        SetModelAsNoLongerNeeded(h)
        ghost = obj
    end

    local function updateHint()
        local entry = BIN_MODELS[idx]
        lib.showTextUI(
            ('Modelo: %s  |  [Q/E] o Rueda: Rotar  |  [G]: Cambiar Contenedor/Papelera  |  [ENTER/Clic]: Colocar  |  [BACKSPACE]: Cancelar'):format(entry.label),
            { position = 'top-center', icon = 'dumpster' }
        )
    end

    updateHint()

    CreateThread(function()
        local aim = raycastCam(14.0)
        spawnGhost(aim)

        while Active do
            Wait(0)
            DisableControlAction(0, 24, true)  -- Ataque / Clic izq
            DisableControlAction(0, 25, true)  -- Apuntar
            DisableControlAction(0, 14, true)  -- Rueda abajo
            DisableControlAction(0, 15, true)  -- Rueda arriba

            aim = raycastCam(14.0)
            local step = IsControlPressed(0, 21) and 0.45 or 1.8 -- SHIFT para precisión fina
            if IsControlPressed(0, 44) then heading = (heading + step) % 360.0 end -- Q
            if IsControlPressed(0, 38) then heading = (heading - step) % 360.0 end -- E
            if IsDisabledControlJustPressed(0, 14) then heading = (heading - 8.0) % 360.0 end
            if IsDisabledControlJustPressed(0, 15) then heading = (heading + 8.0) % 360.0 end

            -- [G] Cambiar entre Contenedor Grande / Papelera Normal / Papelera Interior
            if IsControlJustPressed(0, 47) then
                idx = (idx % #BIN_MODELS) + 1
                spawnGhost(aim)
                updateHint()
            end

            if ghost and DoesEntityExist(ghost) then
                SetEntityCoordsNoOffset(ghost, aim.x, aim.y, aim.z, false, false, false)
                SetEntityHeading(ghost, heading)
                PlaceObjectOnGroundProperly(ghost)
            end

            -- [ENTER] o [Clic Izq] Confirmar colocación
            if IsControlJustPressed(0, 191) or IsDisabledControlJustPressed(0, 24) then
                local finalCoords = (ghost and DoesEntityExist(ghost)) and GetEntityCoords(ghost) or aim
                local finalModel = BIN_MODELS[idx].model
                if ghost and DoesEntityExist(ghost) then DeleteEntity(ghost) end
                ghost = nil
                Active = false
                lib.hideTextUI()
                if callback then
                    callback({
                        saved = true,
                        x = math.floor(finalCoords.x * 100) / 100,
                        y = math.floor(finalCoords.y * 100) / 100,
                        z = math.floor(finalCoords.z * 100) / 100,
                        heading = math.floor(heading * 10) / 10,
                        model = finalModel,
                    })
                end
                break
            end

            -- [BACKSPACE] o [ESC] Cancelar
            if IsControlJustPressed(0, 177) or IsControlJustPressed(0, 200) or IsControlJustPressed(0, 322) then
                if ghost and DoesEntityExist(ghost) then DeleteEntity(ghost) end
                ghost = nil
                Active = false
                lib.hideTextUI()
                if callback then callback({ saved = false }) end
                break
            end
        end
    end)
end
