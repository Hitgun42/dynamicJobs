-- Catálogo de Props de Suciedad Reales y Plantillas de Misiones Predefinidas (1 Clic)
NX = NX or {}

NX.DirtProps = {
    sweep = {
        label = 'Polvo y restos (Barrer suelo)',
        targetLabel = 'Barrer suciedad del suelo',
        icon = 'fa-solid fa-broom',
        duration = 4800,
        scenario = 'WORLD_HUMAN_JANITOR',
        -- Props reales verificados en CodeWalker (basura de suelo, colillas, papeles, latas, hojas)
        models = {
            'prop_rub_litter_01',
            'prop_rub_litter_02',
            'prop_rub_litter_03',
            'prop_rub_litter_03b',
            'prop_rub_litter_03c',
            'prop_rub_litter_04',
            'prop_rub_litter_04b',
            'prop_rub_litter_05',
            'prop_rub_litter_06',
            'prop_rub_litter_07',
            'prop_rub_litter_09',
            'prop_rub_litter_10',
            'ng_proc_litter_plasbot1',
            'ng_proc_litter_plasbot2',
            'ng_proc_litter_plasbot3',
            'ng_proc_sodacan_01a',
            'ng_proc_sodacan_01b',
            'ng_proc_sodacup_01a',
            'ng_proc_paper_news_rag',
            'ng_proc_cigbuts01a',
            'ng_proc_cigbuts02a',
            'ng_proc_cigbuts03a',
            'v_res_tt_litter1',
            'v_res_tt_litter2',
            'v_res_tt_litter3',
        },
    },
    floor = {
        label = 'Charcos y manchas (Fregar suelo)',
        targetLabel = 'Fregar charco / mancha del suelo',
        icon = 'fa-solid fa-soap',
        duration = 5200,
        scenario = 'WORLD_HUMAN_JANITOR',
        -- Decals orgánicos nativos de GTA V (series 9000 solidPool/porousPool + splatters con alfa real, SIN cuadrados)
        decals = {
            {
                id = 'water_puddle',
                targetLabel = 'Fregar charco de agua',
                decalType = 9000, -- solidPool_water (charco real de agua con bordes orgánicos)
                width = 1.65, height = 1.65,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.92,
            },
            {
                id = 'water_puddle_wet',
                targetLabel = 'Secar charco de agua en el suelo',
                decalType = 9005, -- porousPool_water (charco de agua húmeda)
                width = 1.85, height = 1.85,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.90,
            },
            {
                id = 'water_splash',
                targetLabel = 'Fregar salpicadura de agua',
                decalType = 1040, -- splatters_water
                width = 1.45, height = 1.45,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.88,
            },
            {
                id = 'water_hydrant',
                targetLabel = 'Fregar charco grande de agua',
                decalType = 1050, -- splatters_water_hydrant
                width = 1.90, height = 1.90,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.90,
            },
            {
                id = 'oil_pool',
                targetLabel = 'Limpiar charco de aceite',
                decalType = 9002, -- solidPool_oil (charco orgánico real de aceite negro brillante)
                width = 1.60, height = 1.60,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.95,
            },
            {
                id = 'petrol_pool',
                targetLabel = 'Limpiar derrame de líquido / grasa',
                decalType = 9003, -- solidPool_petrol (charco orgánico brillante)
                width = 1.55, height = 1.55,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.92,
                companionProp = 'prop_cs_paper_cup',
            },
            {
                id = 'mud_pool',
                targetLabel = 'Fregar mancha de barro',
                decalType = 9004, -- solidPool_mud (charco/mancha orgánica de barro)
                width = 1.65, height = 1.65,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.92,
            },
            {
                id = 'mud_splatter',
                targetLabel = 'Fregar pisadas de barro',
                decalType = 1020, -- splatters_mud (salpicadura orgánica de barro)
                width = 1.50, height = 1.50,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.88,
            },
            {
                id = 'drink_spill',
                targetLabel = 'Fregar bebida derramada',
                decalType = 9000, -- solidPool_water + vaso caído
                width = 1.35, height = 1.35,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.90,
                companionProp = 'prop_food_bs_cups02',
            },
        },
        models = {
            'prop_food_bs_cups02',
            'prop_cs_paper_cup',
            'ng_proc_sodacup_01a',
            'prop_amb_beer_bottle',
        },
    },
    trash = {
        label = 'Residuos para bolsa',
        targetLabel = 'Recoger basura',
        icon = 'fa-solid fa-trash',
        duration = 3800,
        anim = { dict = 'random@domestic', clip = 'pickup_low', flag = 0 },
        -- Props reales verificados en CodeWalker (bolsas, cajas, restos de comida)
        models = {
            'prop_food_bs_bag_01',
            'prop_food_bs_bag_02',
            'prop_food_bs_bag_03',
            'prop_food_cb_bag_01',
            'prop_food_bag1',
            'prop_food_bag2',
            'prop_cs_paper_cup',
            'prop_cs_bs_cup',
            'prop_rub_binbag_01',
            'prop_rub_binbag_03',
            'prop_rub_binbag_04',
            'prop_rub_binbag_05',
            'prop_ld_rub_binbag_01',
            'prop_rub_boxpile_01',
            'prop_rub_cardpile_01',
            'prop_rub_cardpile_02',
        },
    },
    window = {
        label = 'Ventanas y escaparates',
        targetLabel = 'Limpiar mancha en ventana / cristal',
        icon = 'fa-solid fa-spray-can-sparkles',
        duration = 5000,
        anim = { dict = 'amb@world_human_maid_clean@base', clip = 'base', flag = 49 },
        noProp = true,
        -- Decals orgánicos con alfa real proyectados sobre cristales/ventanas (SIN cuadrados)
        decals = {
            {
                id = 'window_water_splash',
                targetLabel = 'Limpiar salpicadura del cristal',
                decalType = 1040, -- splatters_water
                width = 1.05, height = 1.05,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.85,
            },
            {
                id = 'window_mud_splash',
                targetLabel = 'Limpiar mancha de barro en escaparate',
                decalType = 1020, -- splatters_mud
                width = 0.95, height = 0.95,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.85,
            },
            {
                id = 'window_wet_stain',
                targetLabel = 'Limpiar humedad del escaparate',
                decalType = 9005, -- porousPool_water
                width = 1.00, height = 1.00,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.80,
            },
        },
        models = {},
    },
    surface = {
        label = 'Barras, mesas y paredes',
        targetLabel = 'Limpiar mancha en pared / barra',
        icon = 'fa-solid fa-sponge',
        duration = 4600,
        anim = { dict = 'amb@world_human_maid_clean@base', clip = 'base', flag = 49 },
        noProp = true,
        -- Decals orgánicos con alfa real proyectados sobre paredes, barras y mesas (SIN cuadrados)
        decals = {
            {
                id = 'wall_mud_grime',
                targetLabel = 'Limpiar mancha de suciedad en pared',
                decalType = 1020, -- splatters_mud
                width = 1.15, height = 1.15,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.88,
            },
            {
                id = 'wall_oil_stain',
                targetLabel = 'Limpiar mancha de grasa en pared',
                decalType = 9002, -- solidPool_oil
                width = 0.95, height = 0.95,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.85,
            },
            {
                id = 'bar_water_spill',
                targetLabel = 'Secar líquido derramado en pared / barra',
                decalType = 1040, -- splatters_water
                width = 1.05, height = 1.05,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.85,
            },
            {
                id = 'wall_mud_pool',
                targetLabel = 'Limpiar mancha oscura en pared',
                decalType = 9004, -- solidPool_mud
                width = 1.05, height = 1.05,
                r = 1.0, g = 1.0, b = 1.0, alpha = 0.85,
            },
        },
        models = {},
    },
}

NX.Templates = {
    tow_impound = {
        id = 'tow_impound',
        title = 'Grúa y Depósito Municipal',
        icon = 'fa-solid fa-truck-tow',
        color = '#f97316',
        description = 'Retira vehículos abandonados o siniestrados (siempre desbloqueados) y entrégalos en el Depósito Municipal.',
        defaultJobs = { 'mechanic', 'tow' },
        defaultReward = { cashMin = 300, cashMax = 500, bankMin = 0, bankMax = 0, societyMin = 120, societyMax = 200 },
        vehicleModels = { 'premier', 'asea', 'stanier', 'ingot', 'stratum', 'glendale', 'primo', 'regina', 'blista', 'emperor', 'minivan', 'bison' },
    },
    mechanic = {
        id = 'mechanic',
        title = 'Asistencia Mecánica',
        icon = 'fa-solid fa-wrench',
        color = '#3b82f6',
        description = 'Inspecciona averías con ox_target en vehículos desbloqueados y repáralos en carretera o en el taller.',
        defaultJobs = { 'mechanic' },
        defaultReward = { cashMin = 260, cashMax = 440, bankMin = 0, bankMax = 0, societyMin = 100, societyMax = 180 },
        vehicleModels = { 'premier', 'asea', 'stanier', 'stratum', 'ingot', 'glendale', 'primo', 'regina', 'blista', 'dilettante', 'tailgater' },
        pedModels = { 'a_m_y_business_01', 'a_f_y_business_01', 'a_m_m_bevhills_01', 'a_f_y_tourist_01', 'a_m_y_latino_01' },
        faults = {
            { id = 'flat_tire',    label = 'Pinchazo de rueda',       mode = 'roadside', duration = 6000,  bonus = 70 },
            { id = 'battery',      label = 'Batería descargada',      mode = 'roadside', duration = 6500,  bonus = 90 },
            { id = 'overheat',     label = 'Sobrecalentamiento',      mode = 'roadside', duration = 7500,  bonus = 110 },
            { id = 'engine_block', label = 'Avería grave de motor',   mode = 'workshop', duration = 9500,  bonus = 240 },
            { id = 'transmission', label = 'Fallo de transmisión',    mode = 'workshop', duration = 10500, bonus = 280 },
        },
    },
    taxi = {
        id = 'taxi',
        title = 'Taxista (Avisos Individuales)',
        icon = 'fa-solid fa-taxi',
        color = '#eab308',
        description = 'Cada taxista conectado recibe sus propias llamadas privadas independientes para recoger y trasladar NPCs.',
        defaultJobs = { 'taxi' },
        defaultReward = { cashMin = 140, cashMax = 240, bankMin = 0, bankMax = 0, societyMin = 40, societyMax = 80 },
        pedModels = { 'a_m_m_business_01', 'a_f_m_business_02', 'a_m_y_business_02', 'a_f_y_business_01', 'a_m_m_bevhills_01', 'a_f_y_tourist_01', 'ig_bankman' },
        baseFare = 120,
        farePer100m = 22,
    },
    delivery = {
        id = 'delivery',
        title = 'Repartidor de Comida / Pedidos',
        icon = 'fa-solid fa-utensils',
        color = '#10b981',
        description = 'Recibe pedidos reales (3x3 o 5x5) para preparar en tu local y entregar al NPC. 75% paga / 25% puede robarte sin pagar.',
        defaultJobs = { 'burgershot', 'hotdog', 'delivery', 'pizza' },
        defaultReward = { cashMin = 180, cashMax = 320, bankMin = 0, bankMax = 0, societyMin = 60, societyMax = 110 },
        pedModels = { 'a_m_y_hipster_01', 'a_f_y_hipster_02', 'a_m_m_business_01', 'a_f_y_fitness_01', 'a_m_y_skater_01' },
        payChance = 75,        -- 75% paga, 25% te roba y huye sin pagar
        pricePerUnit = 40,     -- Bonus por cada unidad entregada
        orderSizes = { 3, 5 }, -- Pedidos tipo 3x3 o 5x5
        defaultMenus = {
            { job = '*', foodItem = 'burger', foodLabel = 'Hamburguesa', drinkItem = 'water', drinkLabel = 'Agua' },
        },
        orders = {
            'Pedido 3x3 de la Casa',
            'Pedido 5x5 Familiar',
        },
    },
    news = {
        id = 'news',
        title = 'Noticias / Weazel News',
        icon = 'fa-solid fa-newspaper',
        color = '#a855f7',
        description = 'Cubre eventos poco invasivos en la ciudad (entrevistas, actos culturales, obras municipales y artistas callejeros).',
        defaultJobs = { 'reporter', 'news', 'weazelnews' },
        defaultReward = { cashMin = 220, cashMax = 380, bankMin = 0, bankMax = 0, societyMin = 90, societyMax = 150 },
        events = {
            {
                id = 'street_interview',
                title = 'Entrevista a Pie de Calle',
                description = 'Un ciudadano ofrece declaraciones para una encuesta local. Entrevístalo y fotografía el entorno.',
                mainPed = 'a_f_y_business_01',
                mainScenario = 'WORLD_HUMAN_STAND_MOBILE',
                extraPed = 'a_m_y_business_02',
                extraScenario = 'WORLD_HUMAN_HANG_OUT_STREET',
                interviewLabel = 'Entrevistar ciudadano',
                interviewProgress = 'Entrevistando al ciudadano...',
                filmLabel = 'Hacer fotos de la zona',
                filmProgress = 'Tomando fotografías del entorno...',
                bonus = 40,
            },
            {
                id = 'cultural_event',
                title = 'Evento Cultural / Inauguración',
                description = 'Cubre una pequeña inauguración artística en la acera. Entrevista al organizador y toma fotos del ambiente.',
                mainPed = 'a_m_m_bevhills_02',
                mainScenario = 'WORLD_HUMAN_CLIPBOARD',
                extraPed = 'a_f_y_bevhills_01',
                extraScenario = 'WORLD_HUMAN_STAND_IMPATIENT',
                interviewLabel = 'Entrevistar organizador',
                interviewProgress = 'Grabando declaraciones del evento...',
                filmLabel = 'Fotografiar el evento cultural',
                filmProgress = 'Capturando fotos del acto...',
                bonus = 60,
            },
            {
                id = 'city_maintenance',
                title = 'Obra Municipal / Aviso Vecinal',
                description = 'Un técnico municipal revisa una incidencia menor en la vía pública. Entrevístalo y documenta los trabajos.',
                mainPed = 's_m_y_construct_01',
                mainScenario = 'WORLD_HUMAN_CLIPBOARD',
                cones = true,
                interviewLabel = 'Entrevistar técnico municipal',
                interviewProgress = 'Preguntando por el estado de la obra...',
                filmLabel = 'Grabar reporte de la obra',
                filmProgress = 'Grabando imágenes de la incidencia...',
                bonus = 50,
            },
            {
                id = 'street_artist',
                title = 'Artista Callejero en la Plaza',
                description = 'Un músico callejero ameniza la zona. Entrevístalo brevemente y graba un clip de su actuación.',
                mainPed = 'a_m_y_hipster_01',
                mainScenario = 'WORLD_HUMAN_MUSICIAN',
                extraPed = 'a_f_y_hipster_02',
                extraScenario = 'WORLD_HUMAN_CHEERING',
                interviewLabel = 'Entrevistar al artista callejero',
                interviewProgress = 'Entrevistando al músico...',
                filmLabel = 'Grabar actuación callejera',
                filmProgress = 'Grabando clip de la actuación...',
                bonus = 55,
            },
        },
    },
}
