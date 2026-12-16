-- Auto-instalación SQL, migración segura y auto-poblado de +112 ubicaciones reales
NX = NX or {}
NX.DB = {}

local DB = NX.DB
local U = NX.Utils

local Schema = {
    [[CREATE TABLE IF NOT EXISTS `nx_jobs` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `job_name` VARCHAR(64) NOT NULL,
        `label` VARCHAR(128) NOT NULL DEFAULT '',
        `enabled` TINYINT(1) NOT NULL DEFAULT 1,
        `assign_interval` INT NOT NULL DEFAULT 90,
        `max_concurrent` INT NOT NULL DEFAULT 1,
        `base_cash_min` INT NOT NULL DEFAULT 180,
        `base_cash_max` INT NOT NULL DEFAULT 320,
        `base_society` INT NOT NULL DEFAULT 75,
        `templates` TEXT DEFAULT NULL,
        `job_config` LONGTEXT DEFAULT NULL,
        `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        UNIQUE KEY `uq_nx_jobs_name` (`job_name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;]],

    [[CREATE TABLE IF NOT EXISTS `nx_businesses` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `name` VARCHAR(128) NOT NULL,
        `job_name` VARCHAR(64) NOT NULL,
        `society_account` VARCHAR(64) NOT NULL DEFAULT '',
        `polygon` LONGTEXT DEFAULT NULL,
        `min_z` FLOAT NOT NULL DEFAULT 0,
        `max_z` FLOAT NOT NULL DEFAULT 0,
        `center_x` FLOAT NOT NULL DEFAULT 0,
        `center_y` FLOAT NOT NULL DEFAULT 0,
        `center_z` FLOAT NOT NULL DEFAULT 0,
        `bin_x` FLOAT NOT NULL DEFAULT 0,
        `bin_y` FLOAT NOT NULL DEFAULT 0,
        `bin_z` FLOAT NOT NULL DEFAULT 0,
        `bin_h` FLOAT NOT NULL DEFAULT 0,
        `bin_model` VARCHAR(64) NOT NULL DEFAULT 'prop_dumpster_01a',
        `cleaning_enabled` TINYINT(1) NOT NULL DEFAULT 1,
        `dirt_level` FLOAT NOT NULL DEFAULT 25.0,
        `dirt_rate` FLOAT NOT NULL DEFAULT 3.0,
        `dirt_interval` INT NOT NULL DEFAULT 300,
        `clean_per_prop` FLOAT NOT NULL DEFAULT 12.0,
        `max_props` INT NOT NULL DEFAULT 10,
        `reward_cash` INT NOT NULL DEFAULT 55,
        `enabled` TINYINT(1) NOT NULL DEFAULT 1,
        `last_dirt_update` BIGINT NOT NULL DEFAULT 0,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `idx_nx_biz_job` (`job_name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;]],

    [[CREATE TABLE IF NOT EXISTS `nx_points` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `label` VARCHAR(128) NOT NULL DEFAULT '',
        `point_type` VARCHAR(32) NOT NULL,
        `job_name` VARCHAR(64) NOT NULL DEFAULT '',
        `business_id` INT UNSIGNED DEFAULT NULL,
        `x` FLOAT NOT NULL DEFAULT 0,
        `y` FLOAT NOT NULL DEFAULT 0,
        `z` FLOAT NOT NULL DEFAULT 0,
        `heading` FLOAT NOT NULL DEFAULT 0,
        `radius` FLOAT NOT NULL DEFAULT 3.0,
        `meta` TEXT DEFAULT NULL,
        `enabled` TINYINT(1) NOT NULL DEFAULT 1,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `idx_nx_pt_type` (`point_type`),
        KEY `idx_nx_pt_biz` (`business_id`),
        CONSTRAINT `fk_nx_pt_biz` FOREIGN KEY (`business_id`) REFERENCES `nx_businesses` (`id`) ON DELETE SET NULL
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;]],

    [[CREATE TABLE IF NOT EXISTS `nx_template_settings` (
        `template_id` VARCHAR(32) NOT NULL,
        `enabled` TINYINT(1) NOT NULL DEFAULT 1,
        `config_json` LONGTEXT NOT NULL,
        `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        PRIMARY KEY (`template_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;]],

    [[CREATE TABLE IF NOT EXISTS `nx_mission_history` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `template_id` VARCHAR(32) NOT NULL,
        `mission_title` VARCHAR(128) NOT NULL,
        `job_name` VARCHAR(64) NOT NULL,
        `player_identifier` VARCHAR(80) NOT NULL,
        `player_name` VARCHAR(128) NOT NULL,
        `status` VARCHAR(24) NOT NULL,
        `reward_cash` INT NOT NULL DEFAULT 0,
        `reward_bank` INT NOT NULL DEFAULT 0,
        `reward_society` INT NOT NULL DEFAULT 0,
        `duration_sec` INT NOT NULL DEFAULT 0,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `idx_nx_hist_created` (`created_at`),
        KEY `idx_nx_hist_job` (`job_name`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;]],

    [[CREATE TABLE IF NOT EXISTS `nx_audit_logs` (
        `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
        `admin_identifier` VARCHAR(80) NOT NULL,
        `admin_name` VARCHAR(128) NOT NULL,
        `action` VARCHAR(64) NOT NULL,
        `target` VARCHAR(128) NOT NULL DEFAULT '',
        `details` TEXT DEFAULT NULL,
        `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
        PRIMARY KEY (`id`),
        KEY `idx_nx_audit_created` (`created_at`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;]],
}

function DB.SeedDefaultLocations()
    if type(NX.DefaultLocations) ~= 'table' or #NX.DefaultLocations == 0 then return 0 end
    local existing = MySQL.query.await('SELECT label, point_type FROM nx_points') or {}
    local seen = {}
    for _, r in ipairs(existing) do
        seen[(r.point_type or '') .. '|' .. (r.label or '')] = true
    end
    local inserted = 0
    for _, loc in ipairs(NX.DefaultLocations) do
        local key = (loc.type or '') .. '|' .. (loc.label or '')
        if not seen[key] then
            MySQL.insert.await(
                'INSERT INTO nx_points (label, point_type, job_name, x, y, z, heading, radius, enabled) VALUES (?,?,?,?,?,?,?,?,1)',
                { loc.label, loc.type, loc.job or '', loc.coords.x, loc.coords.y, loc.coords.z, loc.coords.w or 0.0, loc.radius or 3.5 }
            )
            inserted = inserted + 1
        end
    end
    return inserted
end

function DB.Init()
    for _, sql in ipairs(Schema) do
        MySQL.query.await(sql)
    end

    -- Migración segura de columnas del contenedor de basura en instalaciones existentes
    local cols = MySQL.query.await("SHOW COLUMNS FROM `nx_businesses` LIKE 'bin_x'")
    if not cols or #cols == 0 then
        MySQL.query.await([[ALTER TABLE `nx_businesses`
            ADD COLUMN `bin_x` FLOAT NOT NULL DEFAULT 0 AFTER `center_z`,
            ADD COLUMN `bin_y` FLOAT NOT NULL DEFAULT 0 AFTER `bin_x`,
            ADD COLUMN `bin_z` FLOAT NOT NULL DEFAULT 0 AFTER `bin_y`,
            ADD COLUMN `bin_h` FLOAT NOT NULL DEFAULT 0 AFTER `bin_z`]])
    end

    -- Migración segura de columna bin_model en nx_businesses
    local bmCols = MySQL.query.await("SHOW COLUMNS FROM `nx_businesses` LIKE 'bin_model'")
    if not bmCols or #bmCols == 0 then
        MySQL.query.await("ALTER TABLE `nx_businesses` ADD COLUMN `bin_model` VARCHAR(64) NOT NULL DEFAULT 'prop_dumpster_01a' AFTER `bin_h`")
    end

    -- Migración segura de columna job_config en nx_jobs
    local jCols = MySQL.query.await("SHOW COLUMNS FROM `nx_jobs` LIKE 'job_config'")
    if not jCols or #jCols == 0 then
        MySQL.query.await("ALTER TABLE `nx_jobs` ADD COLUMN `job_config` LONGTEXT DEFAULT NULL AFTER `templates`")
    end

    -- Auto-poblar ubicaciones reales (y asegurar las 50 ubicaciones verificadas de delivery)
    local count = tonumber(MySQL.scalar.await('SELECT COUNT(*) FROM nx_points')) or 0
    local delivCount = tonumber(MySQL.scalar.await("SELECT COUNT(*) FROM nx_points WHERE point_type = 'delivery_dropoff' AND job_name = ''")) or 0
    if count < 20 or delivCount < 50 then
        local added = DB.SeedDefaultLocations()
        if added > 0 then
            print(('[nx_dynamicjobs] Auto-instaladas %d ubicaciones reales en Los Santos y Blaine County.'):format(added))
        end
    end
end

-- JOBS
function DB.GetAllJobs()
    local rows = MySQL.query.await('SELECT * FROM nx_jobs ORDER BY id ASC') or {}
    local out = {}
    for _, r in ipairs(rows) do
        out[#out + 1] = {
            id = tonumber(r.id),
            job_name = r.job_name,
            label = r.label ~= '' and r.label or r.job_name,
            enabled = U.ToBool(r.enabled),
            assign_interval = tonumber(r.assign_interval) or 90,
            max_concurrent = tonumber(r.max_concurrent) or 1,
            base_cash_min = tonumber(r.base_cash_min) or 180,
            base_cash_max = tonumber(r.base_cash_max) or 320,
            base_society = tonumber(r.base_society) or 75,
            templates = U.DecodeJson(r.templates, { 'tow_impound', 'mechanic', 'taxi', 'delivery' }),
            job_config = U.DecodeJson(r.job_config, {}),
        }
    end
    return out
end

function DB.SaveJob(d)
    return MySQL.query.await([[INSERT INTO nx_jobs
        (job_name, label, enabled, assign_interval, max_concurrent, base_cash_min, base_cash_max, base_society, templates, job_config)
        VALUES (?,?,?,?,?,?,?,?,?,?)
        ON DUPLICATE KEY UPDATE
            label=VALUES(label), enabled=VALUES(enabled), assign_interval=VALUES(assign_interval),
            max_concurrent=VALUES(max_concurrent), base_cash_min=VALUES(base_cash_min),
            base_cash_max=VALUES(base_cash_max), base_society=VALUES(base_society),
            templates=VALUES(templates), job_config=VALUES(job_config)]], {
        d.job_name, d.label, U.ToBit(d.enabled), d.assign_interval, d.max_concurrent,
        d.base_cash_min, d.base_cash_max, d.base_society, U.EncodeJson(d.templates or {}), U.EncodeJson(d.job_config or {}),
    })
end

function DB.DeleteJob(id)
    return MySQL.update.await('DELETE FROM nx_jobs WHERE id=?', { id })
end

-- BUSINESSES (HOUSING ZONES + DUMPSTER)
function DB.GetAllBusinesses()
    local rows = MySQL.query.await('SELECT * FROM nx_businesses ORDER BY id ASC') or {}
    local out = {}
    for _, r in ipairs(rows) do
        local dirt = tonumber(r.dirt_level) or 0
        out[#out + 1] = {
            id = tonumber(r.id),
            name = r.name,
            job_name = r.job_name,
            society_account = r.society_account or '',
            polygon = U.DecodeJson(r.polygon, {}),
            min_z = tonumber(r.min_z) or 0,
            max_z = tonumber(r.max_z) or 0,
            center_x = tonumber(r.center_x) or 0,
            center_y = tonumber(r.center_y) or 0,
            center_z = tonumber(r.center_z) or 0,
            bin_x = tonumber(r.bin_x) or 0,
            bin_y = tonumber(r.bin_y) or 0,
            bin_z = tonumber(r.bin_z) or 0,
            bin_h = tonumber(r.bin_h) or 0,
            bin_model = (r.bin_model and r.bin_model ~= '') and r.bin_model or 'prop_dumpster_01a',
            cleaning_enabled = U.ToBool(r.cleaning_enabled),
            dirt_level = math.floor(dirt * 10) / 10,
            dirt_info = U.GetDirtInfo(dirt),
            dirt_rate = tonumber(r.dirt_rate) or 3.0,
            dirt_interval = tonumber(r.dirt_interval) or 300,
            clean_per_prop = tonumber(r.clean_per_prop) or 12.0,
            max_props = tonumber(r.max_props) or 10,
            reward_cash = tonumber(r.reward_cash) or 55,
            enabled = U.ToBool(r.enabled),
            last_dirt_update = tonumber(r.last_dirt_update) or os.time(),
        }
    end
    return out
end

function DB.SaveBusiness(d)
    local bModel = (d.bin_model and d.bin_model ~= '') and d.bin_model or 'prop_dumpster_01a'
    local params = {
        d.name, d.job_name, d.society_account, U.EncodeJson(d.polygon or {}),
        d.min_z, d.max_z, d.center_x, d.center_y, d.center_z,
        d.bin_x or 0, d.bin_y or 0, d.bin_z or 0, d.bin_h or 0, bModel,
        U.ToBit(d.cleaning_enabled), d.dirt_level, d.dirt_rate, d.dirt_interval,
        d.clean_per_prop, d.max_props, d.reward_cash, U.ToBit(d.enabled), os.time(),
    }
    if d.id and d.id > 0 then
        params[#params + 1] = d.id
        MySQL.update.await([[UPDATE nx_businesses SET
            name=?, job_name=?, society_account=?, polygon=?, min_z=?, max_z=?,
            center_x=?, center_y=?, center_z=?, bin_x=?, bin_y=?, bin_z=?, bin_h=?, bin_model=?,
            cleaning_enabled=?, dirt_level=?, dirt_rate=?, dirt_interval=?, clean_per_prop=?,
            max_props=?, reward_cash=?, enabled=?, last_dirt_update=? WHERE id=?]], params)
        return d.id
    end
    return MySQL.insert.await([[INSERT INTO nx_businesses
        (name, job_name, society_account, polygon, min_z, max_z, center_x, center_y, center_z,
         bin_x, bin_y, bin_z, bin_h, bin_model, cleaning_enabled, dirt_level, dirt_rate, dirt_interval,
         clean_per_prop, max_props, reward_cash, enabled, last_dirt_update)
        VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)]], params)
end

function DB.UpdateBusinessBin(id, x, y, z, h, model)
    local bModel = (model and model ~= '') and model or 'prop_dumpster_01a'
    return MySQL.update.await('UPDATE nx_businesses SET bin_x=?, bin_y=?, bin_z=?, bin_h=?, bin_model=? WHERE id=?', { x, y, z, h, bModel, id })
end

function DB.UpdateBusinessDirt(id, dirt, ts)
    -- Escritura asíncrona no bloqueante (la caché en memoria ya está actualizada al instante)
    MySQL.update('UPDATE nx_businesses SET dirt_level=?, last_dirt_update=? WHERE id=?', { U.Clamp(dirt, 0, 100), ts or os.time(), id })
end

function DB.DeleteBusiness(id)
    return MySQL.update.await('DELETE FROM nx_businesses WHERE id=?', { id })
end

-- POINTS
function DB.GetAllPoints()
    local rows = MySQL.query.await('SELECT * FROM nx_points ORDER BY id ASC') or {}
    local out = {}
    for _, r in ipairs(rows) do
        out[#out + 1] = {
            id = tonumber(r.id),
            label = r.label or '',
            point_type = r.point_type,
            job_name = r.job_name or '',
            business_id = r.business_id and tonumber(r.business_id) or nil,
            x = tonumber(r.x) or 0,
            y = tonumber(r.y) or 0,
            z = tonumber(r.z) or 0,
            heading = tonumber(r.heading) or 0,
            radius = tonumber(r.radius) or 3.0,
            meta = U.DecodeJson(r.meta, {}),
            enabled = U.ToBool(r.enabled),
        }
    end
    return out
end

function DB.SavePoint(d)
    local bId = (d.business_id and tonumber(d.business_id) and tonumber(d.business_id) > 0) and tonumber(d.business_id) or nil
    local params = { d.label, d.point_type, d.job_name or '', bId, d.x, d.y, d.z, d.heading or 0, d.radius or 3.0, U.EncodeJson(d.meta or {}), U.ToBit(d.enabled == nil and true or d.enabled) }
    if d.id and d.id > 0 then
        params[#params + 1] = d.id
        MySQL.update.await('UPDATE nx_points SET label=?, point_type=?, job_name=?, business_id=?, x=?, y=?, z=?, heading=?, radius=?, meta=?, enabled=? WHERE id=?', params)
        return d.id
    end
    return MySQL.insert.await('INSERT INTO nx_points (label, point_type, job_name, business_id, x, y, z, heading, radius, meta, enabled) VALUES (?,?,?,?,?,?,?,?,?,?,?)', params)
end

function DB.MovePoint(id, x, y, z, heading)
    return MySQL.update.await('UPDATE nx_points SET x=?, y=?, z=?, heading=? WHERE id=?', { x, y, z, heading, id })
end

function DB.DeletePoint(id)
    return MySQL.update.await('DELETE FROM nx_points WHERE id=?', { id })
end

-- TEMPLATE SETTINGS
function DB.GetTemplateSettings()
    local rows = MySQL.query.await('SELECT * FROM nx_template_settings') or {}
    local map = {}
    for _, r in ipairs(rows) do
        map[r.template_id] = { enabled = U.ToBool(r.enabled), config = U.DecodeJson(r.config_json, {}) }
    end
    return map
end

function DB.SaveTemplateSetting(templateId, enabled, config)
    return MySQL.query.await([[INSERT INTO nx_template_settings (template_id, enabled, config_json)
        VALUES (?,?,?) ON DUPLICATE KEY UPDATE enabled=VALUES(enabled), config_json=VALUES(config_json)]], {
        templateId, U.ToBit(enabled), U.EncodeJson(config or {}),
    })
end

-- HISTORY (Por reinicio en memoria, no permanente en BD) & AUDIT
local SessionHistory = { total = 0, completed = 0, totalPaid = 0, recent = {} }

function DB.ResetSessionHistory()
    SessionHistory = { total = 0, completed = 0, totalPaid = 0, recent = {} }
end

function DB.InsertHistory(h)
    local paid = (tonumber(h.reward_cash) or 0) + (tonumber(h.reward_bank) or 0) + (tonumber(h.reward_society) or 0)
    SessionHistory.total = SessionHistory.total + 1
    if h.status == 'completed' then
        SessionHistory.completed = SessionHistory.completed + 1
    end
    SessionHistory.totalPaid = SessionHistory.totalPaid + paid

    table.insert(SessionHistory.recent, 1, {
        template_id = h.template_id or '',
        mission_title = h.mission_title or 'Misión',
        job_name = h.job_name or '',
        player_identifier = h.player_identifier or '',
        player_name = h.player_name or 'Jugador',
        status = h.status or 'completed',
        reward_cash = tonumber(h.reward_cash) or 0,
        reward_bank = tonumber(h.reward_bank) or 0,
        reward_society = tonumber(h.reward_society) or 0,
        duration_sec = tonumber(h.duration_sec) or 0,
        created_at = os.date('%H:%M:%S'),
    })
    if #SessionHistory.recent > 100 then
        table.remove(SessionHistory.recent)
    end
    return true
end

function DB.GetSummaryAndHistory()
    return {
        total = SessionHistory.total,
        completed = SessionHistory.completed,
        totalPaid = SessionHistory.totalPaid,
        recent = SessionHistory.recent,
    }
end

-- AUDIT LOGS (Por reinicio en memoria: se vacía automáticamente en cada reinicio)
local SessionAudit = {}

function DB.InsertAudit(ident, name, action, target, details)
    table.insert(SessionAudit, 1, {
        admin_identifier = ident or '',
        admin_name = name or 'Admin',
        action = action or '',
        target = target or '',
        details = details and U.EncodeJson(details) or '',
        created_at = os.date('%H:%M:%S'),
    })
    if #SessionAudit > 80 then
        table.remove(SessionAudit)
    end
    return true
end

function DB.GetAuditLogs(limit)
    local maxN = U.ClampInt(limit or 60, 1, 80)
    local out = {}
    for i = 1, math.min(maxN, #SessionAudit) do
        out[i] = SessionAudit[i]
    end
    return out
end
