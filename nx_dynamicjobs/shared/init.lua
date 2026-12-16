NX = NX or {}
NX.Bridge = NX.Bridge or {}
NX.FrameworkName = 'standalone'

local function started(res)
    local st = GetResourceState(res)
    return st == 'started' or st == 'starting'
end

if started('qbx_core') then
    NX.FrameworkName = 'qbx'
elseif started('qb-core') then
    NX.FrameworkName = 'qb'
elseif started('es_extended') then
    NX.FrameworkName = 'esx'
end
