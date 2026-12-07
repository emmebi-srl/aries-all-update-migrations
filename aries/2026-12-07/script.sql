-- Supplier invoices to the accountant.
-- Every new supplier invoice (inserted or imported, from the web app or from Delphi) is sent by email to the
-- active accountants as a PDF: header, rows with the production cost type of the product, totals by
-- production cost type and by VAT rate. The PeriodicReportsService sends it (job SupplierInvoiceAccountantSenderJob)
-- with the SMTP of the internal alerts (servizio_alert_configurazione_generale), once the invoice has not been
-- changed for a few minutes: the production cost types asked after the save are then in the PDF. Every send is
-- saved in mail (Tipo_documento fornfattura, sender internal.service) with its eml, like the emails of the users.
-- The web app edits the accountants in Impostazioni > Servizi > Commercialista.

-- 1. Accountants. email accepts more addresses separated by ";". Only the invoices registered from
--    data_inizio_invio are sent: inserting an accountant does not send the old invoices.
CREATE TABLE IF NOT EXISTS `commercialista` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`nome` VARCHAR(100) NOT NULL,
	`email` VARCHAR(255) NOT NULL COMMENT 'Indirizzi separati da ;',
	`attivo` TINYINT(1) NOT NULL DEFAULT 1,
	`data_inizio_invio` DATE NOT NULL COMMENT 'Fatture fornitore registrate da questa data',
	`note` VARCHAR(500) NULL DEFAULT NULL,
	`data_ins` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
	`data_mod` DATETIME NULL DEFAULT NULL,
	`utente_ins` INT(11) NULL DEFAULT NULL,
	`utente_mod` INT(11) NULL DEFAULT NULL,
	PRIMARY KEY (`id`)
)
COLLATE='latin1_swedish_ci'
ENGINE=InnoDB;

-- 2. Sends of a supplier invoice to an accountant, one row per invoice and accountant. data_invio NULL = not
--    sent yet: the job retries at every run until tentativi reaches its limit, ultimo_errore says why.
--    The key of the invoice follows the editor (id / year changes) and its deletion.
CREATE TABLE IF NOT EXISTS `fornfattura_invio_commercialista` (
	`id` INT(11) NOT NULL AUTO_INCREMENT,
	`id_fattura` INT(11) NOT NULL,
	`anno` INT(11) NOT NULL,
	`id_commercialista` INT(11) NOT NULL,
	`data_invio` DATETIME NULL DEFAULT NULL,
	`tentativi` INT(11) NOT NULL DEFAULT 0,
	`data_ultimo_tentativo` DATETIME NULL DEFAULT NULL,
	`ultimo_errore` VARCHAR(1000) NULL DEFAULT NULL,
	`destinatari` VARCHAR(255) NULL DEFAULT NULL COMMENT 'Indirizzi usati per l invio',
	`data_ins` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
	PRIMARY KEY (`id`),
	UNIQUE INDEX `uq_fornfattura_invio_commercialista` (`id_fattura`, `anno`, `id_commercialista`),
	INDEX `idx_fornfattura_invio_commercialista_comm` (`id_commercialista`),
	CONSTRAINT `FK_fornfattura_invio_commercialista_fattura` FOREIGN KEY (`id_fattura`, `anno`) REFERENCES `fornfattura` (`Id_fattura`, `anno`) ON UPDATE CASCADE ON DELETE CASCADE,
	CONSTRAINT `FK_fornfattura_invio_commercialista_comm` FOREIGN KEY (`id_commercialista`) REFERENCES `commercialista` (`id`) ON UPDATE CASCADE ON DELETE CASCADE
)
COLLATE='latin1_swedish_ci'
ENGINE=InnoDB;

-- 3. The job looks for the new invoices by registration date.
SET @fornfattura_registrazione_index_sql = IF(
	EXISTS (
		SELECT 1 FROM information_schema.STATISTICS
		WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'fornfattura' AND INDEX_NAME = 'idx_fornfattura_data_registrazione'
	),
	'SELECT 1',
	'ALTER TABLE `fornfattura` ADD INDEX `idx_fornfattura_data_registrazione` (`Data_registrazione`)'
);
PREPARE fornfattura_registrazione_index_statement FROM @fornfattura_registrazione_index_sql;
EXECUTE fornfattura_registrazione_index_statement;
DEALLOCATE PREPARE fornfattura_registrazione_index_statement;
