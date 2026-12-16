-- Wrapper unificado de cuentas de sociedad (Renewed-Banking, qbx_management, qb-management, esx_addonaccount)
NX = NX or {}
NX.Bridge = NX.Bridge or {}
local Soc = {}
NX.Bridge.Society = Soc

local function started(res) local s = GetResourceState(res) return s == 'started' or s == 'starting' end

local provider = 'none'
if started('Renewed-Banking') then provider = 'renewed'
elseif started('qbx_management') then provider = 'qbx'
elseif started('qb-management') then provider = 'qb'
elseif started('esx_addonaccount') then provider = 'esx' end

Soc.Provider = provider

function Soc.AddMoney(account, amount, reason)
    account = NX.Utils.SanitizeString(account, 64)
    amount = math.floor(tonumber(amount) or 0)
    if account == '' or amount <= 0 then return false end

    if provider == 'renewed' then
        -- Funciona tanto con nombre de sociedad (ej. 'mechanic') como con ID/IBAN de cuenta en bank_accounts_new
        local ok, r = pcall(function() return exports['Renewed-Banking']:addAccountMoney(account, amount) end)
        if ok and r ~= false then
            pcall(function()
                exports['Renewed-Banking']:handleTransaction(account, reason or 'NX DynamicJobs', amount, reason or 'Ingreso por servicio', 'Sistema', account, 'deposit')
            end)
            return true
        end
        -- Fallback: si es un IBAN personal o CitizenID de un jugador conectado en Qbox/QBCore
        if NX.Bridge.Framework then
            for _, src in ipairs(NX.Bridge.Framework.GetPlayers()) do
                local p = NX.Bridge.Framework.GetPlayer(src)
                local pd = p and p.PlayerData
                local iban = pd and pd.charinfo and pd.charinfo.account
                local cid = pd and pd.citizenid
                if (iban and tostring(iban) == account) or (cid and tostring(cid) == account) then
                    NX.Bridge.Framework.AddMoney(src, 'bank', amount, reason or 'nx_dynamicjobs')
                    return true
                end
            end
        end
        return false
    elseif provider == 'qbx' then
        local ok, r = pcall(function() return exports.qbx_management:AddMoney(account, amount) end)
        return ok and r ~= false
    elseif provider == 'qb' then
        local ok, r = pcall(function() return exports['qb-management']:AddMoney(account, amount) end)
        return ok and r ~= false
    elseif provider == 'esx' then
        local p = promise.new()
        local name = account:find('^society_') and account or ('society_' .. account)
        TriggerEvent('esx_addonaccount:getSharedAccount', name, function(acc)
            if acc then acc.addMoney(amount) p:resolve(true) else p:resolve(false) end
        end)
        return Citizen.Await(p)
    end
    return false
end
