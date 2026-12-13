-- Fonctions de consultation des places et de la liste d’attente.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

CREATE OR REPLACE FUNCTION places_disponibles(p_groupe IN groupes.id_groupe%TYPE)
RETURN NUMBER IS v_places NUMBER;
BEGIN
    SELECT places_disponibles INTO v_places FROM v_groupes WHERE id_groupe=p_groupe;
        RETURN v_places;

    EXCEPTION WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001,'Groupe inexistant');
END;
/



CREATE OR REPLACE FUNCTION position_attente(p_inscription IN inscriptions.id_inscription%TYPE)
RETURN NUMBER IS v_position NUMBER;
BEGIN
 SELECT position INTO v_position FROM v_attente WHERE id_inscription=p_inscription;
 RETURN v_position;
EXCEPTION WHEN NO_DATA_FOUND THEN RETURN NULL;
END;
/
