-- SDICoop.
-- 1. ENABLE_SDI_TEST_ENVIRONMENT: when 1 the module FATTURA SDI asks Collaudo / Produzione before sending,
--    otherwise it sends straight to production and the Web API refuses the collaudo sends (sdi-send?test=true).
--    On for Emmebi (P.IVA 04371390263), which is doing the SdI interoperability tests; off elsewhere.
-- 2. Path "SDI" in the documents of the gestionale (DEFAULT\SDI\): SdICoopService saves there sent invoices,
--    received invoices and notifications ({SDI}\test|production\<category>\yyyy\MM\<id>\<file>), the Web API
--    reads the received invoices from there. Without it SdICoop:StorageRoot of the appsettings is used.
-- A rerun keeps the values already there (they may have been changed by hand).

INSERT INTO `environment_variables` (`var_key`, `var_value`)
SELECT
	'ENABLE_SDI_TEST_ENVIRONMENT',
	IF(EXISTS (SELECT 1 FROM `azienda` WHERE `partita_iva` = '04371390263'), '1', '0')
FROM DUAL
WHERE NOT EXISTS (
	SELECT 1 FROM `environment_variables` WHERE `var_key` = 'ENABLE_SDI_TEST_ENVIRONMENT'
);

INSERT INTO `configurazione_percorsi` (`Percorso`, `Tipo_percorso`)
SELECT
	-- CHAR(92) = backslash.
	CONCAT(`Percorso`, IF(RIGHT(`Percorso`, 1) = CHAR(92), '', CHAR(92)), 'SDI', CHAR(92)),
	'SDI'
FROM `configurazione_percorsi`
WHERE `Tipo_percorso` = 'DEFAULT'
	AND NOT EXISTS (
		SELECT 1 FROM (SELECT `Tipo_percorso` FROM `configurazione_percorsi` WHERE `Tipo_percorso` = 'SDI') AS existing
	)
LIMIT 1;
