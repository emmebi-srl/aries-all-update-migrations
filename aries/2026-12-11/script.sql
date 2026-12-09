-- Role "AI Assistant" (app_name aries_assistant): who can use the AI assistant of Aries, on the web and on the
-- Android app. Users without it don't see the assistant and the Web API answers 403. Assigned from the web user
-- management, like the other roles.
-- On Emmebi every existing user gets it when the role is created, so nobody loses the assistant they already use;
-- other companies assign it by hand. A rerun doesn't give it back to users it was taken from.

DROP PROCEDURE IF EXISTS sp_tmp;
DELIMITER $$

CREATE PROCEDURE sp_tmp()
BEGIN
	DECLARE is_emmebi BIT(1) DEFAULT 0;
	DECLARE role_id INT DEFAULT NULL;

	SELECT `id` INTO role_id FROM `utente_roles` WHERE `app_name` = 'aries_assistant' LIMIT 1;

	IF role_id IS NULL THEN
		INSERT INTO `utente_roles` (`nome`, `descrizione`, `app_name`, `max_utenti_assegnabili`, `min_utenti_assegnabili`)
		VALUES ('AI Assistant', 'Can use the Aries AI assistant (web and Android app).', 'aries_assistant', 1000, 0);
		SET role_id = LAST_INSERT_ID();

		SELECT COUNT(*) > 0
		INTO is_emmebi
		FROM `azienda`
		WHERE `partita_iva` = '04371390263';

		IF is_emmebi THEN
			INSERT IGNORE INTO `utente_utente_roles` (`id_utente`, `id_utente_roles`)
			SELECT `Id_utente`, role_id
			FROM `utente`
			WHERE `Nome` <> 'internal.service';
		END IF;
	END IF;
END$$

DELIMITER ;

CALL sp_tmp();
DROP PROCEDURE IF EXISTS sp_tmp;
