if NX.FrameworkName ~= 'qbx' then return end

local F = {}
NX.Bridge.Framework = F

if IsDuplicityVersion() then
    function F.GetPlayer(src) return exports.qbx_core:GetPlayer(src) end

    function F.GetIdentifier(src)
        local p = F.GetPlayer(src)
        return p and p.PlayerData and p.PlayerData.citizenid or nil
    end

    function F.GetPlayerName(src)
        local p = F.GetPlayer(src)
        if p and p.PlayerData and p.PlayerData.charinfo then
            local c = p.PlayerData.charinfo
            return ('%s %s'):format(c.firstname or '', c.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
        end
        return GetPlayerName(src) or ('ID ' .. tostring(src))
    end

    function F.GetJob(src)
        local p = F.GetPlayer(src)
        if not p or not p.PlayerData or not p.PlayerData.job then return nil end
        local j = p.PlayerData.job
        return {
            name = j.name or 'unemployed',
            label = j.label or j.name or 'unemployed',
            grade = tonumber(j.grade and j.grade.level) or 0,
            onduty = j.onduty == true,
        }
    end

    function F.GetPlayers()
        local out = {}
        for _, src in ipairs(GetPlayers()) do out[#out + 1] = tonumber(src) end
        return out
    end

    function F.AddMoney(src, account, amount, reason)
        local p = F.GetPlayer(src)
        if not p or amount <= 0 then return false end
        return p.Functions.AddMoney(account == 'bank' and 'bank' or 'cash', math.floor(amount), reason or 'nx_dynamicjobs') ~= false
    end

    function F.HasAdminGroup(src)
        for _, g in ipairs(NX.Config.Permissions.FrameworkGroups or {}) do
            if IsPlayerAceAllowed(src, 'group.' .. g) then return true end
        end
        return false
    end

    function F.GetServerJobs()
        local ok, jobs = pcall(function() return exports.qbx_core:GetJobs() end)
        local out = {}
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
        local pd = exports.qbx_core:GetPlayerData()
        if not pd or not pd.job then return { name = 'unemployed', grade = 0, onduty = false } end
        return {
            name = pd.job.name or 'unemployed',
            label = pd.job.label or pd.job.name or 'unemployed',
            grade = tonumber(pd.job.grade and pd.job.grade.level) or 0,
            onduty = pd.job.onduty == true,
        }
    end

    RegisterNetEvent('QBCore:Client:OnJobUpdate', function() TriggerEvent('nx_dynamicjobs:client:jobUpdated') end)
    RegisterNetEvent('QBCore:Client:SetDuty', function() TriggerEvent('nx_dynamicjobs:client:jobUpdated') end)
    RegisterNetEvent('qbx_core:client:onGroupUpdate', function() TriggerEvent('nx_dynamicjobs:client:jobUpdated') end)
    RegisterNetEvent('qbx_core:client:onJobUpdate', function() TriggerEvent('nx_dynamicjobs:client:jobUpdated') end)
    RegisterNetEvent('qbx_core:client:onSetDuty', function() TriggerEvent('nx_dynamicjobs:client:jobUpdated') end)
    RegisterNetEvent('QBCore:Client:OnPlayerLoaded', function() TriggerEvent('nx_dynamicjobs:client:playerLoaded') end)
end
