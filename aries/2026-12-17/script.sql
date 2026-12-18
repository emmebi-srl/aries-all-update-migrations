-- Internal alert "Promemoria scarico massivo fatture fornitori" (Id 8): without Fisconline/Entratel credentials (no daily
-- download from Fatture e Corrispettivi: few companies can get them) the supplier invoices that don't reach the SDICoop
-- channel are recovered only with the Servizi massivi, requested by hand from Aries web and signed by the legal
-- representative. The SdICoop service emails the alert recipients (servizio_alert_ricevente) every Valore days since the
-- last completed bulk download (since the first check when never done), at most twice, with the SMTP of the internal
-- alerts. Tipo_intervallo 2 = IntervalDays, the only type allowed for this alert. Without recipients the emails go to the
-- SdICoop fallback recipients (AlertEmails / SdI rejection analysis). The service tracks the reminders itself;
-- Data_ultima_esecuzione is set to now like the other alerts. Recipients are added only for Emmebi.
INSERT IGNORE INTO `servizio_alert_configurazione`
  (`Id`, `Nome`, `Cartella`, `Tipo_intervallo`, `Valore`, `Numero_mesi`, `Data_ultima_esecuzione`,
   `Oggetto_email`, `Corpo_email`, `Data_mod`, `Utente_mod`)
VALUES (
  8,
  'Promemoria scarico massivo fatture fornitori',
  'PROMEMORIA SCARICO MASSIVO',
  2,
  10,
  0,
  CURRENT_TIMESTAMP,
  '[ARIES] RICHIEDERE LO SCARICO MASSIVO DELLE FATTURE FORNITORI',
  'Da qualche giorno non viene richiesto lo scarico massivo delle fatture fornitori dall''Agenzia delle Entrate.',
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
			(8, 'amministrazione@emmebi.tv.it', 1);
	END IF;
END
$$

DELIMITER ;

CALL sp_tmp();
DROP PROCEDURE IF EXISTS sp_tmp;
