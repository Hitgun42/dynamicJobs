NX = NX or {}
NX.Utils = {}

local U = NX.Utils

function U.ToBool(v)
    return v == true or v == 1 or v == '1' or v == 'true'
end

function U.ToBit(v)
    return U.ToBool(v) and 1 or 0
end

function U.Clamp(v, minVal, maxVal)
    v = tonumber(v) or minVal or 0
    if minVal and v < minVal then return minVal end
    if maxVal and v > maxVal then return maxVal end
    return v
end

function U.ClampInt(v, minVal, maxVal)
    return math.floor(U.Clamp(v, minVal, maxVal) + 0.5)
end

function U.SanitizeString(v, maxLen)
    if v == nil then return '' end
    if type(v) == 'number' then v = tostring(v) end
    if type(v) ~= 'string' then return '' end
    v = v:gsub('[\r\n\t]+', ' '):gsub('^%s+', ''):gsub('%s+$', '')
    maxLen = maxLen or 128
    if #v > maxLen then v = v:sub(1, maxLen) end
    return v
end

function U.SanitizeId(v, maxLen)
    return U.SanitizeString(v, maxLen or 64):lower():gsub('[^a-z0-9_%-]', '')
end

function U.DecodeJson(raw, fb)
    if type(raw) == 'table' then return raw end
    if type(raw) ~= 'string' or raw == '' then return fb or {} end
    local ok, res = pcall(json.decode, raw)
    return (ok and type(res) == 'table') and res or (fb or {})
end

function U.EncodeJson(v)
    local ok, res = pcall(json.encode, v or {})
    return ok and res or '{}'
end

function U.Contains(list, val)
    if type(list) ~= 'table' then return false end
    for _, x in pairs(list) do if x == val then return true end end
    return false
end

function U.TableCount(t)
    if type(t) ~= 'table' then return 0 end
    local c = 0
    for _ in pairs(t) do c = c + 1 end
    return c
end

function U.Distance3D(a, b)
    if not a or not b then return math.huge end
    local dx = (tonumber(a.x) or 0) - (tonumber(b.x) or 0)
    local dy = (tonumber(a.y) or 0) - (tonumber(b.y) or 0)
    local dz = (tonumber(a.z) or 0) - (tonumber(b.z) or 0)
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function U.GetDirtInfo(dirt)
    dirt = U.Clamp(dirt, 0, 100)
    for _, lvl in ipairs(NX.Config.Cleaning.Levels) do
        if dirt <= lvl.max then return lvl end
    end
    return NX.Config.Cleaning.Levels[#NX.Config.Cleaning.Levels]
end

-- Geometría 2D para polígonos estilo Housing (distribución automática de suciedad)
function U.PointInPolygon(x, y, poly)
    if type(poly) ~= 'table' or #poly < 3 then return false end
    local inside = false
    local j = #poly
    for i = 1, #poly do
        local xi, yi = tonumber(poly[i].x) or 0, tonumber(poly[i].y) or 0
        local xj, yj = tonumber(poly[j].x) or 0, tonumber(poly[j].y) or 0
        local intersect = ((yi > y) ~= (yj > y)) and (x < (xj - xi) * (y - yi) / ((yj - yi) ~= 0 and (yj - yi) or 0.0001) + xi)
        if intersect then inside = not inside end
        j = i
    end
    return inside
end

function U.PolygonBounds(poly)
    if type(poly) ~= 'table' or #poly == 0 then
        return { minX = 0, maxX = 0, minY = 0, maxY = 0, cx = 0, cy = 0, cz = 0 }
    end
    local minX, maxX = math.huge, -math.huge
    local minY, maxY = math.huge, -math.huge
    local sx, sy, sz = 0, 0, 0
    for _, p in ipairs(poly) do
        local px, py, pz = tonumber(p.x) or 0, tonumber(p.y) or 0, tonumber(p.z) or 0
        if px < minX then minX = px end
        if px > maxX then maxX = px end
        if py < minY then minY = py end
        if py > maxY then maxY = py end
        sx, sy, sz = sx + px, sy + py, sz + pz
    end
    local n = #poly
    return { minX = minX, maxX = maxX, minY = minY, maxY = maxY, cx = sx / n, cy = sy / n, cz = sz / n }
end

function U.RandomPointInPolygon(poly, baseZ)
    if type(poly) ~= 'table' or #poly < 3 then return nil end
    local b = U.PolygonBounds(poly)
    for _ = 1, 25 do
        local rx = b.minX + math.random() * (b.maxX - b.minX)
        local ry = b.minY + math.random() * (b.maxY - b.minY)
        if U.PointInPolygon(rx, ry, poly) then
            return {
                x = math.floor(rx * 100) / 100,
                y = math.floor(ry * 100) / 100,
                z = tonumber(baseZ) or b.cz,
                heading = math.random(0, 359) + 0.0,
            }
        end
    end
    return { x = b.cx, y = b.cy, z = tonumber(baseZ) or b.cz, heading = math.random(0, 359) + 0.0 }
end
