-- Deleting a report group (resoconto) gives its reports back: the linked reports still A RESOCONTO (stato 4)
-- go back to DA FATTURARE (1), as when they are unlinked one by one. Before, they stayed A RESOCONTO with no
-- report group and could not be found any more among the reports to put in a report group.
-- Used by Delphi (TReportGroupRepository.Delete) and by the Web API, which calls it in its own transaction:
-- no START TRANSACTION here, it would commit the caller's one.

DROP PROCEDURE IF EXISTS sp_ariesReportGroupDeleteByIdAndYear;
DELIMITER //
CREATE PROCEDURE `sp_ariesReportGroupDeleteByIdAndYear`(
	enter_id INT(11),
	enter_year INT(11),
	OUT result TINYINT
)
BEGIN
	SET result = 0;

	UPDATE rapporto
	INNER JOIN resoconto_rapporto
		ON resoconto_rapporto.id_rapporto = rapporto.id_rapporto
		AND resoconto_rapporto.anno = rapporto.anno
	SET rapporto.Stato = 1
	WHERE resoconto_rapporto.id_resoconto = enter_id
		AND resoconto_rapporto.anno_reso = enter_year
		AND rapporto.Stato = 4;

	-- resoconto_rapporto and resoconto_totali go with it (FK ON DELETE CASCADE).
	DELETE FROM resoconto
	WHERE id_resoconto = enter_id AND anno = enter_year;

	SET result = 1;
END//
DELIMITER ;
