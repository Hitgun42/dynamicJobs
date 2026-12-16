fx_version 'cerulean'
game 'gta5'

name 'nx_dynamicjobs'
author 'NX Dynamic Jobs'
description 'Misiones dinámicas en 1 clic y gestión visual de establecimientos estilo Housing (QBOX / QBCore / ESX).'
version '1.0.0'

lua54 'yes'
use_experimental_fxv2_oal 'yes'

shared_scripts {
    '@ox_lib/init.lua',
    'config/config.lua',
    'config/locales.lua',
    'config/templates.lua',
    'config/default_locations.lua',
    'shared/utils.lua',
    'shared/init.lua',
}

client_scripts {
    'bridge/framework/qbx.lua',
    'bridge/framework/qb.lua',
    'bridge/framework/esx.lua',
    'bridge/vehiclekeys.lua',
    'client/main.lua',
    'client/housing_zone.lua',
    'client/cleaning.lua',
    'client/tow_impound.lua',
    'client/mechanic.lua',
    'client/taxi.lua',
    'client/delivery.lua',
    'client/news.lua',
    'client/missions_core.lua',
    'client/nui.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'bridge/framework/qbx.lua',
    'bridge/framework/qb.lua',
    'bridge/framework/esx.lua',
    'bridge/inventory.lua',
    'bridge/society.lua',
    'bridge/vehiclekeys.lua',
    'server/database.lua',
    'server/rewards.lua',
    'server/main.lua',
    'server/cleaning.lua',
    'server/tow_impound.lua',
    'server/taxi.lua',
    'server/missions_core.lua',
    'server/scheduler.lua',
    'server/admin.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
    'html/assets/logo.svg',
}

dependencies {
    '/server:7290',
    '/onesync',
    'ox_lib',
    'ox_target',
    'oxmysql',
}
