-- Digital signature of the documents (first use: the e-invoices sent to the SdI from the web). The signature is
-- manual: the user downloads the file, signs it with their own software (Dike, ArubaSign...) and uploads the .p7m.
-- tipo_cliente.firma_documenti_richiesta: the customers of the type need signed documents. The public administration
-- (Id_tipo 1000, FPA12) always needs it; the migration sets the flag on it only when it creates the column.

DROP PROCEDURE IF EXISTS sp_tmp;
DELIMITER $$

CREATE PROCEDURE sp_tmp()
BEGIN
	IF NOT EXISTS (
		SELECT 1 FROM information_schema.COLUMNS
		WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'tipo_cliente' AND COLUMN_NAME = 'firma_documenti_richiesta'
	) THEN
		ALTER TABLE `tipo_cliente` ADD COLUMN `firma_documenti_richiesta` TINYINT(1) NOT NULL DEFAULT 0
			COMMENT '1 = i documenti per i clienti di questo tipo vanno firmati digitalmente';
		UPDATE `tipo_cliente` SET `firma_documenti_richiesta` = 1 WHERE `Id_tipo` = 1000;
	END IF;
END$$

DELIMITER ;

CALL sp_tmp();
DROP PROCEDURE IF EXISTS sp_tmp;


-- Internal alert "Scadenza password Fisconline/Entratel" (Id 7): the SdICoop service downloads the received invoices
-- from Fatture e Corrispettivi with Fisconline/Entratel credentials whose password expires every 90 days. It emails
-- the alert recipients (servizio_alert_ricevente) Valore days before the expiry, then 7, 3 and 1 day before, with the
-- SMTP of the internal alerts. Tipo_intervallo 5 = DaysBefore, the only type allowed for this alert.
-- Without recipients the reminders go to the SdICoop fallback recipients (AlertEmails / SdI rejection analysis).
-- The service doesn't use Data_ultima_esecuzione (it tracks the reminders per password); it is set to now like the
-- other alerts. Recipients are added only for Emmebi.
INSERT IGNORE INTO `servizio_alert_configurazione`
  (`Id`, `Nome`, `Cartella`, `Tipo_intervallo`, `Valore`, `Numero_mesi`, `Data_ultima_esecuzione`,
   `Oggetto_email`, `Corpo_email`, `Data_mod`, `Utente_mod`)
VALUES (
  7,
  'Scadenza password Fisconline/Entratel',
  'SCADENZA PASSWORD FISCONLINE',
  5,
  15,
  0,
  CURRENT_TIMESTAMP,
  '[ARIES] PASSWORD FISCONLINE/ENTRATEL IN SCADENZA',
  'La password usata da Aries per scaricare le fatture fornitore dal portale Fatture e Corrispettivi sta per scadere.',
  CURRENT_TIMESTAMP,
  1
);

DROP PROCEDURE IF EXISTS sp_tmp;
DELIMITER $$

CREATE PROCEDURE sp_tmp()
BEGIN
	DECLARE is_emmebi BIT(1) DEFAULT 0;

	SELECT COUNT(*) > 0
	INTO is_emmebi
	FROM azienda
	WHERE partita_iva = '04371390263';

	IF is_emmebi THEN
		INSERT IGNORE INTO `servizio_alert_ricevente` (`Id_servizio`, `Email`, `Utente_ins`)
		VALUES
			(7, 'amministrazione@emmebi.tv.it', 1);
	END IF;
END
$$

DELIMITER ;

CALL sp_tmp();
DROP PROCEDURE IF EXISTS sp_tmp;
