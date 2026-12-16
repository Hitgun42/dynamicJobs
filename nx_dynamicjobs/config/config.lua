NX = NX or {}
NX.Config = {
    Debug = false,
    Locale = 'es', -- 'es' | 'en'

    Commands = {
        AdminPanel = 'misionesadmin',
        PlayerPanel = 'misiones',
        CancelMission = 'cancelarmision',
    },

    PlayerPanelKey = 'F7',

    Permissions = {
        Ace = 'nx_dynamicjobs.admin',
        FallbackAces = { 'admin', 'qbx.admin', 'command' },
        FrameworkGroups = { 'admin', 'superadmin', 'god' },
    },

    Scheduler = {
        Enabled = true,
        TickSeconds = 15,
        DefaultInterval = 90,
        OfferTimeout = 45,
        OffDutyCancel = true,
        AllowPlayerCancel = true,
        -- Mínimo de jugadores totales conectados en el servidor (0 = se gestiona desde /misionesadmin)
        MinPlayersOnline = 0,
        -- Mínimo de empleados de servicio en el mismo trabajo por defecto (si no se fija otro valor en /misionesadmin)
        MinOnDutyDefault = 1,
        -- Mínimo de jugadores conectados específico por tipo de misión (opcional, 0 = usa MinPlayersOnline)
        MinPlayersByTemplate = {
            tow_impound = 0,
            mechanic = 0,
            taxi = 0,
            delivery = 0,
            news = 0,
        },
    },

    Cleaning = {
        Enabled = true,
        TickSeconds = 60,
        MaxPropsPerBusiness = 14,
        LockTimeoutSeconds = 45,
        DefaultRewardCash = 55,
        Levels = {
            { max = 25,  key = 'clean',      label = 'Limpio',     color = '#22c55e', propRatio = 0.15 },
            { max = 50,  key = 'light_dirt', label = 'Poco sucio', color = '#eab308', propRatio = 0.40 },
            { max = 75,  key = 'dirty',      label = 'Sucio',      color = '#f97316', propRatio = 0.70 },
            { max = 100, key = 'very_dirty', label = 'Muy sucio',  color = '#ef4444', propRatio = 1.00 },
        },
    },

    Security = {
        MaxInteractDistance = 14.0,
        MaxVehicleDistance = 22.0,
        RateLimitMs = 500,
        MaxRewardCash = 50000,
        MaxRewardBank = 50000,
        MaxRewardSociety = 50000,
    },

    -- Canal de Logs de Discord (Webhook)
    Discord = {
        Enabled = true,
        Webhook = '', -- Pega aquí la URL de tu Webhook de Discord (Ajustes del canal -> Integraciones -> Webhooks)
        BotName = 'NX DynamicJobs · Logs',
        Avatar = '',
        LogMissions = true,  -- Misiones completadas, robadas, canceladas y expiradas
        LogCleaning = true,  -- Limpieza de locales y entregas de basura al contenedor
        LogAdmin = true,     -- Cambios desde /misionesadmin y /forzarmision
    },
}
