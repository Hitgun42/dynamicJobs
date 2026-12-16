-- Recompensas 100% Server-Side (Anti-Exploit)
NX = NX or {}
NX.Rewards = {}

local U = NX.Utils

local function roll(minV, maxV, cap)
    minV = U.ClampInt(minV or 0, 0, cap)
    maxV = U.ClampInt(maxV or minV, minV, cap)
    if maxV <= minV then return minV end
    return math.random(minV, maxV)
end

function NX.Rewards.Grant(src, cfg, societyAccount, bonusCash, reason)
    if not src or src <= 0 then return { cash = 0, bank = 0, society = 0 } end
    cfg = type(cfg) == 'table' and cfg or {}

    -- Si la misión tiene el pago de dinero desactivado desde el panel admin, paga exactamente $0
    if cfg.payEnabled == false then
        return { cash = 0, bank = 0, society = 0 }
    end

    local sec = NX.Config.Security
    local effectiveBonus = (cfg.includeBonus == false) and 0 or (tonumber(bonusCash) or 0)

    local cash = U.ClampInt(roll(cfg.cashMin or cfg.cash or 0, cfg.cashMax or cfg.cashMin or 0, sec.MaxRewardCash) + effectiveBonus, 0, sec.MaxRewardCash)
    local bank = roll(cfg.bankMin or cfg.bank or 0, cfg.bankMax or cfg.bankMin or 0, sec.MaxRewardBank)
    local society = roll(cfg.societyMin or cfg.society or 0, cfg.societyMax or cfg.societyMin or 0, sec.MaxRewardSociety)

    if cash > 0 and NX.Bridge.Framework then
        NX.Bridge.Framework.AddMoney(src, 'cash', cash, reason or 'nx_dynamicjobs')
    end
    if bank > 0 and NX.Bridge.Framework then
        NX.Bridge.Framework.AddMoney(src, 'bank', bank, reason or 'nx_dynamicjobs')
    end
    if society > 0 and societyAccount and societyAccount ~= '' and NX.Bridge.Society then
        NX.Bridge.Society.AddMoney(societyAccount, society)
    end
    if type(cfg.items) == 'table' and NX.Bridge.Inventory then
        for _, it in ipairs(cfg.items) do
            if it.item and it.item ~= '' then
                NX.Bridge.Inventory.AddItem(src, it.item, it.amount or 1)
            end
        end
    end

    return { cash = cash, bank = bank, society = society }
end
