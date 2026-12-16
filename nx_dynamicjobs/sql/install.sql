-- ============================================================================
-- nx_dynamicjobs - Esquema Relacional Completo (Auto-creado al iniciar)
-- ============================================================================

CREATE TABLE IF NOT EXISTS `nx_jobs` (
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
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    UNIQUE KEY `uq_nx_jobs_name` (`job_name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `nx_businesses` (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `nx_points` (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `nx_template_settings` (
    `template_id` VARCHAR(32) NOT NULL,
    `enabled` TINYINT(1) NOT NULL DEFAULT 1,
    `config_json` LONGTEXT NOT NULL,
    `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    PRIMARY KEY (`template_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `nx_mission_history` (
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
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `nx_audit_logs` (
    `id` INT UNSIGNED NOT NULL AUTO_INCREMENT,
    `admin_identifier` VARCHAR(80) NOT NULL,
    `admin_name` VARCHAR(128) NOT NULL,
    `action` VARCHAR(64) NOT NULL,
    `target` VARCHAR(128) NOT NULL DEFAULT '',
    `details` TEXT DEFAULT NULL,
    `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (`id`),
    KEY `idx_nx_audit_created` (`created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
