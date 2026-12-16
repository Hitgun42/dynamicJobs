-- Wrapper unificado de inventarios (ox_inventory, qs-inventory, qb-inventory, esx)
NX = NX or {}
NX.Bridge = NX.Bridge or {}
local Inv = {}
NX.Bridge.Inventory = Inv

local function started(res) local s = GetResourceState(res) return s == 'started' or s == 'starting' end

local provider = 'none'
if started('ox_inventory') then provider = 'ox'
elseif started('qs-inventory') then provider = 'qs'
elseif started('qb-inventory') then provider = 'qb'
elseif NX.FrameworkName == 'esx' then provider = 'esx' end

Inv.Provider = provider

function Inv.AddItem(src, item, amount, meta)
    item = NX.Utils.SanitizeString(item, 64)
    amount = NX.Utils.ClampInt(amount, 1, 25)
    if item == '' or amount <= 0 then return false end

    if provider == 'ox' then
        return exports.ox_inventory:AddItem(src, item, amount, meta) ~= false
    elseif provider == 'qs' then
        return exports['qs-inventory']:AddItem(src, item, amount, nil, meta) ~= false
    elseif provider == 'qb' then
        return exports['qb-inventory']:AddItem(src, item, amount, false, meta) ~= false
    elseif provider == 'esx' and NX.Bridge.Framework then
        local p = NX.Bridge.Framework.GetPlayer(src)
        if p and p.addInventoryItem then p.addInventoryItem(item, amount) return true end
    end
    return false
end

function Inv.GetItemCount(src, item)
    item = NX.Utils.SanitizeString(item, 64)
    if item == '' then return 0 end

    if provider == 'ox' then
        local count = exports.ox_inventory:Search(src, 'count', item)
        return tonumber(count) or 0
    elseif provider == 'qs' then
        local ok, count = pcall(function() return exports['qs-inventory']:GetItemTotalAmount(src, item) end)
        return (ok and tonumber(count)) or 0
    elseif provider == 'qb' then
        local ok, count = pcall(function() return exports['qb-inventory']:GetItemCount(src, item) end)
        if ok and count then return tonumber(count) or 0 end
        local p = NX.Bridge.Framework and NX.Bridge.Framework.GetPlayer(src)
        if p and p.Functions and p.Functions.GetItemByName then
            local it = p.Functions.GetItemByName(item)
            return (it and tonumber(it.amount or it.count)) or 0
        end
    elseif provider == 'esx' and NX.Bridge.Framework then
        local p = NX.Bridge.Framework.GetPlayer(src)
        if p and p.getInventoryItem then
            local it = p.getInventoryItem(item)
            return (it and tonumber(it.count)) or 0
        end
    end
    return 0
end

function Inv.RemoveItem(src, item, amount)
    item = NX.Utils.SanitizeString(item, 64)
    amount = NX.Utils.ClampInt(amount, 1, 100)
    if item == '' or amount <= 0 then return false end

    if provider == 'ox' then
        return exports.ox_inventory:RemoveItem(src, item, amount) ~= false
    elseif provider == 'qs' then
        return exports['qs-inventory']:RemoveItem(src, item, amount) ~= false
    elseif provider == 'qb' then
        return exports['qb-inventory']:RemoveItem(src, item, amount) ~= false
    elseif provider == 'esx' and NX.Bridge.Framework then
        local p = NX.Bridge.Framework.GetPlayer(src)
        if p and p.removeInventoryItem then p.removeInventoryItem(item, amount) return true end
    end
    return false
end
