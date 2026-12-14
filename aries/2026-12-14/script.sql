-- Payments of an invoice follow its due dates.
-- fattura_pagamenti.id_pagamento is the due date of the installment (yyyymmdd), computed from the invoice date and
-- the payment condition. When one of the two changed, the payment stayed on the old due date: the invoice was still
-- PAGATA (the status only counts the payments) but its installment came back as unpaid in the invoices statement.
-- Used by Delphi and by the Web API.

-- Call it BEFORE the update of fattura.data / fattura.cond_pagamento and in the same transaction: it needs the old
-- values to pair the installments (first with first, second with second...). No START TRANSACTION here, it would
-- commit the caller's one. On a result other than 1 nothing has been changed and the caller must not save.
--  1 = done (or nothing to do)
--  0 = invoice not found
-- -1 = the number of installments changes and there are payments or prepayments: can't tell which installment is paid
-- -2 = both the old and the new due date already have a payment
DROP PROCEDURE IF EXISTS sp_ariesInvoicePaymentRealign;
DELIMITER //
CREATE PROCEDURE `sp_ariesInvoicePaymentRealign`(
	IN invoice_id INT(11),
	IN invoice_year INT(11),
	IN new_invoice_date DATE,
	IN new_payment_condition_id INT(11),
	OUT result TINYINT
)
realign: BEGIN
	DECLARE old_invoice_date DATE;
	DECLARE old_payment_condition_id INT(11);
	DECLARE old_status INT(11);
	DECLARE old_installments INT(11);
	DECLARE new_installments INT(11);

	SELECT data, cond_pagamento, Stato
		INTO old_invoice_date, old_payment_condition_id, old_status
	FROM fattura
	WHERE fattura.Id_fattura = invoice_id AND fattura.anno = invoice_year;

	IF old_invoice_date IS NULL THEN
		SET result = 0;
		LEAVE realign;
	END IF;

	SET result = 1;

	IF old_invoice_date = new_invoice_date AND old_payment_condition_id = new_payment_condition_id THEN
		LEAVE realign;
	END IF;

	-- Due dates before and after, numbered from the first one.
	DROP TEMPORARY TABLE IF EXISTS tmp_realign_old;
	DROP TEMPORARY TABLE IF EXISTS tmp_realign_new;
	DROP TEMPORARY TABLE IF EXISTS tmp_realign_map;

	CREATE TEMPORARY TABLE tmp_realign_old (
		position INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
		payment_id INT NOT NULL,
		UNIQUE KEY (payment_id)
	);
	CREATE TEMPORARY TABLE tmp_realign_new LIKE tmp_realign_old;

	INSERT INTO tmp_realign_old (payment_id)
	SELECT DISTINCT CAST(DATE_FORMAT(LAST_DAY(old_invoice_date + INTERVAL g.mesi MONTH) + INTERVAL g.giorni DAY, '%Y%m%d') AS UNSIGNED) AS due
	FROM condizioni_giorno g
	WHERE g.id_condizione = old_payment_condition_id
	ORDER BY due;

	INSERT INTO tmp_realign_new (payment_id)
	SELECT DISTINCT CAST(DATE_FORMAT(LAST_DAY(new_invoice_date + INTERVAL g.mesi MONTH) + INTERVAL g.giorni DAY, '%Y%m%d') AS UNSIGNED) AS due
	FROM condizioni_giorno g
	WHERE g.id_condizione = new_payment_condition_id
	ORDER BY due;

	SELECT COUNT(*) INTO old_installments FROM tmp_realign_old;
	SELECT COUNT(*) INTO new_installments FROM tmp_realign_new;

	IF old_installments <> new_installments THEN
		IF EXISTS (SELECT 1 FROM fattura_pagamenti p WHERE p.id_fattura = invoice_id AND p.anno = invoice_year AND p.data IS NOT NULL)
			OR EXISTS (SELECT 1 FROM fattura_acconto a WHERE a.id_fattura = invoice_id AND a.anno = invoice_year) THEN
			SET result = -1;
		END IF;
		LEAVE realign;
	END IF;

	-- target_moves: the new due date is also an old one, whose payment is going to move too (30/60 -> 60/90 days).
	CREATE TEMPORARY TABLE tmp_realign_map (
		old_id INT NOT NULL PRIMARY KEY,
		new_id INT NOT NULL,
		target_moves TINYINT NOT NULL DEFAULT 0,
		UNIQUE KEY (new_id)
	);
	INSERT INTO tmp_realign_map (old_id, new_id)
	SELECT o.payment_id, n.payment_id
	FROM tmp_realign_old o
		INNER JOIN tmp_realign_new n ON n.position = o.position
	WHERE o.payment_id <> n.payment_id;

	IF NOT EXISTS (SELECT 1 FROM tmp_realign_map) THEN
		LEAVE realign;
	END IF;

	UPDATE tmp_realign_map m
		INNER JOIN tmp_realign_old o ON o.payment_id = m.new_id
	SET m.target_moves = 1;

	-- Payments left on the new due date by an old change: the paid one wins, two paid ones can't be merged.
	IF EXISTS (
		SELECT 1
		FROM tmp_realign_map m
			INNER JOIN fattura_pagamenti p ON p.id_fattura = invoice_id AND p.anno = invoice_year AND p.id_pagamento = m.old_id
			INNER JOIN fattura_pagamenti t ON t.id_fattura = invoice_id AND t.anno = invoice_year AND t.id_pagamento = m.new_id
		WHERE m.target_moves = 0 AND p.data IS NOT NULL AND t.data IS NOT NULL
	) THEN
		SET result = -2;
		LEAVE realign;
	END IF;

	DELETE p
	FROM fattura_pagamenti p
		INNER JOIN tmp_realign_map m ON m.old_id = p.id_pagamento AND m.target_moves = 0
		INNER JOIN fattura_pagamenti t ON t.id_fattura = p.id_fattura AND t.anno = p.anno AND t.id_pagamento = m.new_id
	WHERE p.id_fattura = invoice_id AND p.anno = invoice_year AND p.data IS NULL AND t.data IS NOT NULL;

	DELETE t
	FROM fattura_pagamenti t
		INNER JOIN tmp_realign_map m ON m.new_id = t.id_pagamento AND m.target_moves = 0
		INNER JOIN fattura_pagamenti p ON p.id_fattura = t.id_fattura AND p.anno = t.anno AND p.id_pagamento = m.old_id
	WHERE t.id_fattura = invoice_id AND t.anno = invoice_year AND t.data IS NULL;

	-- Two steps through a negative id where id_pagamento is in the primary key: the new id of an installment can be
	-- the old one of the next.
	UPDATE fattura_pagamenti p
		INNER JOIN tmp_realign_map m ON m.old_id = p.id_pagamento
	SET p.id_pagamento = -m.new_id
	WHERE p.id_fattura = invoice_id AND p.anno = invoice_year;

	UPDATE fattura_pagamenti p
	SET p.id_pagamento = -p.id_pagamento
	WHERE p.id_fattura = invoice_id AND p.anno = invoice_year AND p.id_pagamento < 0;

	UPDATE fattura_pagamenti_comunicazione c
		INNER JOIN tmp_realign_map m ON m.old_id = c.id_pagamento
	SET c.id_pagamento = -m.new_id
	WHERE c.id_fattura = invoice_id AND c.anno = invoice_year;

	-- Numbered after the communications already on the new due date.
	UPDATE fattura_pagamenti_comunicazione c
		LEFT JOIN (
			SELECT e.id_pagamento, MAX(e.id_comunicazione) AS last_id
			FROM fattura_pagamenti_comunicazione e
			WHERE e.id_fattura = invoice_id AND e.anno = invoice_year AND e.id_pagamento > 0
			GROUP BY e.id_pagamento
		) existing ON existing.id_pagamento = -c.id_pagamento
	SET c.id_comunicazione = c.id_comunicazione + IFNULL(existing.last_id, 0),
		c.id_pagamento = -c.id_pagamento
	WHERE c.id_fattura = invoice_id AND c.anno = invoice_year AND c.id_pagamento < 0;

	UPDATE fattura_sollecito_numeri s
		INNER JOIN tmp_realign_map m ON m.old_id = s.id_pagamento
	SET s.id_pagamento = -m.new_id
	WHERE s.fattura = invoice_id AND s.anno_fattura = invoice_year;

	DELETE s
	FROM fattura_sollecito_numeri s
		INNER JOIN fattura_sollecito_numeri e
			ON e.id_sollecito = s.id_sollecito AND e.fattura = s.fattura AND e.anno_fattura = s.anno_fattura AND e.id_pagamento = -s.id_pagamento
	WHERE s.fattura = invoice_id AND s.anno_fattura = invoice_year AND s.id_pagamento < 0;

	UPDATE fattura_sollecito_numeri s
	SET s.id_pagamento = -s.id_pagamento
	WHERE s.fattura = invoice_id AND s.anno_fattura = invoice_year AND s.id_pagamento < 0;

	UPDATE fattura_acconto a
		INNER JOIN tmp_realign_map m ON m.old_id = a.id_pagamento
	SET a.id_pagamento = m.new_id
	WHERE a.id_fattura = invoice_id AND a.anno = invoice_year;

	UPDATE prima_nota n
		INNER JOIN tmp_realign_map m ON m.old_id = n.id_pagamento
	SET n.id_pagamento = m.new_id
	WHERE n.id_fattura = invoice_id AND n.anno_fattura = invoice_year;

	-- The triggers of fattura_pagamenti evaluate the status again: moving a payment must not change it
	-- (a preinvoice or an invoice marked NON PAGATA would become IN ATTESA DI PAGAMENTO).
	UPDATE fattura
	SET Stato = old_status
	WHERE fattura.Id_fattura = invoice_id AND fattura.anno = invoice_year AND Stato <> old_status;
END//
DELIMITER ;

-- Result 0: not saved (also when the payments can't follow the new date).
DROP PROCEDURE IF EXISTS sp_ariesInvoiceUpdateDate;
DELIMITER //
CREATE  PROCEDURE `sp_ariesInvoiceUpdateDate`(
	IN `invoice_id` INT(11),
	IN `invoice_year` INT(11),
	IN `invoice_date` DATE,
	OUT result BIT(11)
)
BEGIN
	DECLARE realign_result TINYINT DEFAULT 0;
	DECLARE payment_condition_id INT(11);
	DECLARE `_rollback` BOOL DEFAULT 0;
	DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET `_rollback` = 1;
	
	SET Result = 1; 
	
	START TRANSACTION;
	
	SELECT cond_pagamento
		INTO payment_condition_id
	FROM fattura
	WHERE id_fattura = invoice_id AND anno = invoice_year;
	
	CALL sp_ariesInvoicePaymentRealign(invoice_id, invoice_year, invoice_date, payment_condition_id, realign_result);
	
	IF NOT `_rollback` AND realign_result = 1 THEN
		UPDATE fattura
		SET `Data` = invoice_date 
		WHERE id_fattura = invoice_id AND anno = invoice_year;
	END IF;
	
	IF `_rollback` OR realign_result <> 1 THEN
	  ROLLBACK;
	  SET Result = 0; 
	ELSE
		COMMIT; 
	END IF;
				
END//
DELIMITER ;

-- Result: the one of sp_ariesInvoicePaymentRealign, 0 also on error.
DROP PROCEDURE IF EXISTS sp_ariesInvoiceSetPaymentCondition;
DELIMITER //
CREATE  PROCEDURE `sp_ariesInvoiceSetPaymentCondition`(
	IN enter_id INT(11), 
	IN enter_year INT(11),
	IN payment_condition_id INT(11),
	OUT Result INT(11)
	
)
BEGIN
	DECLARE realign_result TINYINT DEFAULT 0;
	DECLARE invoice_date DATE;
	DECLARE `_rollback` BOOL DEFAULT 0;
	DECLARE CONTINUE HANDLER FOR SQLEXCEPTION SET `_rollback` = 1;

	START TRANSACTION;

	SELECT data
		INTO invoice_date
	FROM fattura
	WHERE Id_fattura = enter_id AND anno = enter_year;

	CALL sp_ariesInvoicePaymentRealign(enter_id, enter_year, invoice_date, payment_condition_id, realign_result);

	IF NOT `_rollback` AND realign_result = 1 THEN
		UPDATE fattura
		SET cond_pagamento = payment_condition_id
		WHERE Id_fattura = enter_id AND anno = enter_year;
	END IF;

	IF `_rollback` THEN
		ROLLBACK;
		SET Result = 0;
	ELSEIF realign_result <> 1 THEN
		ROLLBACK;
		SET Result = realign_result;
	ELSE
		COMMIT;
		SET Result = 1;
	END IF;
	
END//
DELIMITER ;

-- 1 when invoices or supplier invoices with payments or prepayments use the condition: changing its installments
-- would move all their due dates.
DROP PROCEDURE IF EXISTS sp_ariesPaymentConditionHasPayments;
DELIMITER //
CREATE PROCEDURE `sp_ariesPaymentConditionHasPayments`(
	IN payment_condition_id INT(11),
	OUT result TINYINT
)
BEGIN
	SET result = EXISTS (
			SELECT 1 FROM fattura f
				INNER JOIN fattura_pagamenti p ON p.id_fattura = f.Id_fattura AND p.anno = f.anno AND p.data IS NOT NULL
			WHERE f.cond_pagamento = payment_condition_id)
		OR EXISTS (
			SELECT 1 FROM fattura f
				INNER JOIN fattura_acconto a ON a.id_fattura = f.Id_fattura AND a.anno = f.anno
			WHERE f.cond_pagamento = payment_condition_id)
		OR EXISTS (
			SELECT 1 FROM fornfattura f
				INNER JOIN fornfattura_pagamenti p ON p.id_fattura = f.Id_fattura AND p.anno = f.anno AND p.data IS NOT NULL
			WHERE f.cond_pagamento = payment_condition_id)
		OR EXISTS (
			SELECT 1 FROM fornfattura f
				INNER JOIN fornfattura_acconto a ON a.id_fattura = f.Id_fattura AND a.anno = f.anno
			WHERE f.cond_pagamento = payment_condition_id);
END//
DELIMITER ;
