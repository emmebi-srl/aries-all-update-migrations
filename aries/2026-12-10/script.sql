-- Conversations of the web AI assistant (Assistente AI).
-- Every user sees only their own conversations, kept until they delete them. The title is set from the first
-- question and can be changed by the user (titolo_manuale = 1). The Web API sends to the model the history saved
-- here, not the one of the browser.

-- 1. Conversations.
CREATE TABLE IF NOT EXISTS `assistente_conversazione` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`id_utente` INT(11) NOT NULL,
	`titolo` VARCHAR(200) NOT NULL,
	`titolo_manuale` TINYINT(1) NOT NULL DEFAULT 0 COMMENT '1 = scelto dall utente',
	`data_ins` DATETIME NOT NULL,
	`data_mod` DATETIME NOT NULL COMMENT 'Ultimo messaggio o modifica',
	PRIMARY KEY (`id`),
	INDEX `idx_assistente_conversazione_utente` (`id_utente`, `data_mod`)
)
DEFAULT CHARSET=utf8mb4
COLLATE='utf8mb4_general_ci'
ENGINE=InnoDB;

-- 2. Messages, in order of posizione. dati_json holds the tool calls and the proposed actions of an answer
--    ({"tool_calls": [...], "actions": [...]}), with the recipients of an action already confirmed.
CREATE TABLE IF NOT EXISTS `assistente_conversazione_messaggio` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`id_conversazione` INT(11) NOT NULL,
	`posizione` INT(11) NOT NULL,
	`ruolo` VARCHAR(20) NOT NULL COMMENT 'user o assistant',
	`contenuto` MEDIUMTEXT NOT NULL,
	`dati_json` MEDIUMTEXT NULL DEFAULT NULL,
	`data_ins` DATETIME NOT NULL,
	PRIMARY KEY (`id`),
	INDEX `idx_assistente_conversazione_messaggio_conv` (`id_conversazione`, `posizione`),
	CONSTRAINT `FK_assistente_conversazione_messaggio_conv` FOREIGN KEY (`id_conversazione`) REFERENCES `assistente_conversazione` (`id`) ON UPDATE CASCADE ON DELETE CASCADE
)
DEFAULT CHARSET=utf8mb4
COLLATE='utf8mb4_general_ci'
ENGINE=InnoDB;

-- 3. Sessions of the AI provider (OpenClaw) used by a conversation: one per model call. They hold the conversation
--    and the data the tools returned, so they are deleted on the provider with the conversation. eliminata = 1 once
--    the provider deleted it (right after the answer when elimina_sessione_dopo_esito is set).
CREATE TABLE IF NOT EXISTS `assistente_conversazione_sessione` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`id_conversazione` INT(11) NOT NULL,
	`id_sessione` VARCHAR(100) NOT NULL,
	`eliminata` TINYINT(1) NOT NULL DEFAULT 0,
	`data_ins` DATETIME NOT NULL,
	PRIMARY KEY (`id`),
	UNIQUE INDEX `uq_assistente_conversazione_sessione` (`id_sessione`),
	INDEX `idx_assistente_conversazione_sessione_conv` (`id_conversazione`),
	CONSTRAINT `FK_assistente_conversazione_sessione_conv` FOREIGN KEY (`id_conversazione`) REFERENCES `assistente_conversazione` (`id`) ON UPDATE CASCADE ON DELETE CASCADE
)
DEFAULT CHARSET=utf8mb4
COLLATE='utf8mb4_general_ci'
ENGINE=InnoDB;
