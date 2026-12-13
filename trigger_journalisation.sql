-- Utilise les tables INSCRIPTIONS et HISTORIQUE_INSCRIPTIONS du schéma commun.
CREATE OR REPLACE TRIGGER trg_historique
     AFTER INSERT OR UPDATE OF statut ON inscriptions
     FOR EACH ROW

BEGIN
     IF INSERTING THEN
          INSERT INTO historique_inscriptions(id_inscription,ancien_statut,nouveau_statut,operation)
          VALUES(:NEW.id_inscription,NULL,:NEW.statut,'DEMANDE');

     ELSIF :OLD.statut <> :NEW.statut THEN  
          INSERT INTO historique_inscriptions(id_inscription,ancien_statut,nouveau_statut,operation)
          VALUES(:NEW.id_inscription,:OLD.statut,:NEW.statut,
                    CASE 
                         WHEN :NEW.statut='ANNULEE' THEN 'ANNULATION'
                         WHEN :OLD.statut='ATTENTE' AND :NEW.statut='CONFIRMEE' THEN 'PROMOTION'
                         ELSE 'MODIFICATION' END);
     END IF;
END;
/
