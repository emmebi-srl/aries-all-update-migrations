-- Invoice print module 7 "FATTURA SDI" (Delphi TFInvoices): preview and sending of the FatturaPA through the
-- Aries Web API (POST api/invoice/{year}/{id}/einvoice and .../sdi-send, SDICoop), instead of the Delphi
-- writer and the PEC. Active only on Emmebi, the only installation with SdICoopService. Buttons: preview
-- (anteprima) and send (mail); print, PDF and fax are not used.
-- A rerun keeps the row as it is (Attivo may have been changed by hand).

INSERT INTO `stampante_moduli` (
	`id_documento`,
	`modulo`,
	`Id_modulo`,
	`mail`,
	`pdf`,
	`fax`,
	`stampa`,
	`anteprima`,
	`File_name`,
	`Report_name`,
	`Attivo`
)
SELECT
	4,
	'FATTURA SDI',
	7,
	b'1',
	b'0',
	b'0',
	b'0',
	b'1',
	NULL,
	NULL,
	IF(EXISTS (SELECT 1 FROM `azienda` WHERE `partita_iva` = '04371390263'), b'1', b'0')
FROM DUAL
WHERE NOT EXISTS (
	SELECT 1 FROM `stampante_moduli` WHERE `id_documento` = 4 AND `Id_modulo` = 7
);

-- XML format, like module 6 (FATTURA PA).
INSERT IGNORE INTO `stampante_moduli_formati` (`Id_modulo`, `Id_documento`, `Id_formato`)
VALUES (7, 4, 5);
