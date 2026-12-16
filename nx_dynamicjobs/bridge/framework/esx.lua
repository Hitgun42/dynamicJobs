if NX.FrameworkName ~= 'esx' then return end

local ESX = exports['es_extended']:getSharedObject()
local F = {}
NX.Bridge.Framework = F

if IsDuplicityVersion() then
    function F.GetPlayer(src) return ESX.GetPlayerFromId(src) end

    function F.GetIdentifier(src)
        local p = F.GetPlayer(src)
        return p and p.identifier or nil
    end

    function F.GetPlayerName(src)
        local p = F.GetPlayer(src)
        return (p and p.getName and p.getName()) or GetPlayerName(src) or ('ID ' .. tostring(src))
    end

    function F.GetJob(src)
        local p = F.GetPlayer(src)
        if not p or not p.job then return nil end
        local j = p.job
        local onduty = true
        if j.onDuty ~= nil then onduty = j.onDuty == true end
        if j.name and j.name:sub(1, 3) == 'off' then onduty = false end
        return {
            name = j.name or 'unemployed',
            label = j.label or j.name or 'unemployed',
            grade = tonumber(j.grade) or 0,
            onduty = onduty,
        }
    end

    function F.GetPlayers()
        local out = {}
        for _, src in ipairs(GetPlayers()) do out[#out + 1] = tonumber(src) end
        return out
    end

    function F.AddMoney(src, account, amount)
        local p = F.GetPlayer(src)
        if not p or amount <= 0 then return false end
        if account == 'bank' then p.addAccountMoney('bank', math.floor(amount)) else p.addMoney(math.floor(amount)) end
        return true
    end

    function F.HasAdminGroup(src)
        local p = F.GetPlayer(src)
        if not p or not p.getGroup then return false end
        return NX.Utils.Contains(NX.Config.Permissions.FrameworkGroups, p.getGroup())
    end

    function F.GetServerJobs()
        local out = {}
        local ok, jobs = pcall(function() return ESX.GetJobs() end)
        if ok and type(jobs) == 'table' then
            for name, data in pairs(jobs) do
                out[#out + 1] = { name = name, label = data.label or name }
            end
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out
    end
else
    function F.GetPlayerJob()
        local pd = ESX.GetPlayerData()
        if not pd or not pd.job then return { name = 'unemployed', grade = 0, onduty = false } end
        local j = pd.job
        local onduty = true
        if j.onDuty ~= nil then onduty = j.onDuty == true end
        if j.name and j.name:sub(1, 3) == 'off' then onduty = false end
        return {
            name = j.name or 'unemployed',
            label = j.label or j.name or 'unemployed',
            grade = tonumber(j.grade) or 0,
            onduty = onduty,
        }
    end

    RegisterNetEvent('esx:setJob', function() TriggerEvent('nx_dynamicjobs:client:jobUpdated') end)
    RegisterNetEvent('esx:playerLoaded', function() TriggerEvent('nx_dynamicjobs:client:playerLoaded') end)
end
