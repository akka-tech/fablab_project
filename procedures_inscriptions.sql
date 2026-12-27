-- Les procédures ne COMMIT pas : appelant responsable de la transaction.
-- En cas d'erreur, annulation des modifications propres à la procédure.
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK


CREATE OR REPLACE PACKAGE pkg_fablab_inscriptions AS
    PROCEDURE inscrire_etudiant(p_etudiant IN etudiants.id_etudiant%TYPE,
                                p_groupe IN groupes.id_groupe%TYPE,
                                p_statut OUT VARCHAR2);

    PROCEDURE annuler_inscription(p_inscription IN inscriptions.id_inscription%TYPE,
                                     p_etudiant IN etudiants.id_etudiant%TYPE);

    PROCEDURE modifier_groupe(p_groupe NUMBER, p_jour VARCHAR2, p_capacite NUMBER, p_statut VARCHAR2);
    PROCEDURE supprimer_atelier(p_atelier NUMBER);
    FUNCTION groupe_actif(p_etudiant NUMBER, p_atelier NUMBER) RETURN VARCHAR2;
    FUNCTION action_groupe(p_statut VARCHAR2, p_places NUMBER) RETURN VARCHAR2;
    FUNCTION peut_annuler(p_statut VARCHAR2) RETURN NUMBER;
END pkg_fablab_inscriptions;
/

CREATE OR REPLACE PACKAGE BODY pkg_fablab_inscriptions AS
 -- Tous les changements d'occupation passent par le même verrou parent.
 PROCEDURE verrouiller(p_groupe IN NUMBER,p_ligne OUT groupes%ROWTYPE) IS

 BEGIN
    SELECT * INTO p_ligne FROM groupes WHERE id_groupe=p_groupe FOR UPDATE;

    EXCEPTION WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20001,'Groupe inexistant');
 END;


PROCEDURE promouvoir(p_groupe IN NUMBER,p_nb IN NUMBER) IS
                        CURSOR c_attente(cp_groupe NUMBER) IS
                        SELECT id_inscription FROM v_attente
                        WHERE id_groupe=cp_groupe ORDER BY position;
                        v_id inscriptions.id_inscription%TYPE;
 BEGIN
    IF p_nb <= 0 THEN 
        RETURN; 
    END IF;

    OPEN c_attente(p_groupe);
    FOR k IN 1..p_nb LOOP
        FETCH c_attente INTO v_id;
        EXIT WHEN c_attente%NOTFOUND;
        UPDATE inscriptions SET statut='CONFIRMEE' WHERE id_inscription=v_id;
    END LOOP;
    CLOSE c_attente;
 END;


 FUNCTION groupe_actif(p_etudiant NUMBER, p_atelier NUMBER) RETURN VARCHAR2 IS
    v_nom groupes.nom_groupe%TYPE;
 BEGIN
    SELECT MIN(g.nom_groupe) INTO v_nom
      FROM inscriptions i JOIN groupes g ON g.id_groupe=i.id_groupe
     WHERE i.id_etudiant=p_etudiant AND g.id_atelier=p_atelier
       AND i.statut IN ('CONFIRMEE','ATTENTE');
    RETURN v_nom;
 END;

 FUNCTION action_groupe(p_statut VARCHAR2, p_places NUMBER) RETURN VARCHAR2 IS
 BEGIN
    IF p_statut='FERME' THEN RETURN 'FERME'; END IF;
    IF p_places>0 THEN RETURN 'CONFIRMEE'; END IF;
    RETURN 'ATTENTE';
 END;

 FUNCTION peut_annuler(p_statut VARCHAR2) RETURN NUMBER IS
 BEGIN
    RETURN CASE WHEN p_statut IN ('CONFIRMEE','ATTENTE') THEN 1 ELSE 0 END;
 END;

 PROCEDURE modifier_groupe(p_groupe NUMBER, p_jour VARCHAR2, p_capacite NUMBER, p_statut VARCHAR2) IS
    v_g groupes%ROWTYPE;
    v_date DATE;
    v_confirmes NUMBER;
 BEGIN
    SAVEPOINT sp_groupe;
    v_date := TO_DATE(p_jour DEFAULT NULL ON CONVERSION ERROR, 'FXYYYY-MM-DD');
    IF v_date IS NULL OR v_date-TRUNC(v_date,'IW')<>5
       OR p_statut IS NULL OR p_statut NOT IN ('OUVERT','FERME')
       OR p_capacite IS NULL OR p_capacite NOT BETWEEN 1 AND 999999
       OR TRUNC(p_capacite)<>p_capacite THEN
       RAISE_APPLICATION_ERROR(-20008,'Date, capacite ou statut invalide');
    END IF;
    verrouiller(p_groupe,v_g);
    SELECT COUNT(*) INTO v_confirmes FROM inscriptions
     WHERE id_groupe=p_groupe AND statut='CONFIRMEE';
    IF p_capacite<v_confirmes THEN
       RAISE_APPLICATION_ERROR(-20009,'Capacite inferieure au nombre de confirmations');
    END IF;
    UPDATE groupes SET date_atelier=v_date, capacite=p_capacite, statut=p_statut
     WHERE id_groupe=p_groupe;
    IF p_capacite>v_g.capacite THEN
       promouvoir(p_groupe,p_capacite-v_confirmes);
    END IF;
 EXCEPTION WHEN OTHERS THEN
    ROLLBACK TO sp_groupe;
    RAISE;
 END;

 PROCEDURE supprimer_atelier(p_atelier NUMBER) IS
    v_id ateliers.id_atelier%TYPE;
 BEGIN
    SAVEPOINT sp_atelier;
    SELECT id_atelier INTO v_id FROM ateliers WHERE id_atelier=p_atelier FOR UPDATE;
    -- La clé étrangère protège aussi les inscriptions annulées.
    DELETE FROM groupes WHERE id_atelier=p_atelier;
    DELETE FROM ateliers WHERE id_atelier=p_atelier;
 EXCEPTION
    WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20010,'Atelier introuvable');
    WHEN OTHERS THEN ROLLBACK TO sp_atelier; RAISE;
 END;

 PROCEDURE inscrire_etudiant(p_etudiant IN etudiants.id_etudiant%TYPE,
                               p_groupe IN groupes.id_groupe%TYPE,
                               p_statut OUT VARCHAR2) IS v_g groupes%ROWTYPE; 
    v_n NUMBER;
    v_e NUMBER; 
    v_stat inscriptions.statut%TYPE;
    e_ferme EXCEPTION; 
    e_double EXCEPTION;
    e_atelier_deja_actif EXCEPTION;
 BEGIN
    SAVEPOINT sp_inscrire;
    -- Deux demandes du même étudiant doivent se suivre, même pour deux groupes distincts.
    SELECT id_etudiant INTO v_e FROM etudiants WHERE id_etudiant=p_etudiant FOR UPDATE;
    verrouiller(p_groupe,v_g);

    IF v_g.statut='FERME' THEN 
        RAISE e_ferme; 
    END IF;

    SELECT COUNT(*) INTO v_n FROM inscriptions WHERE id_etudiant=p_etudiant AND id_groupe=p_groupe;

    IF v_n>0 THEN RAISE e_double; END IF;
    IF groupe_actif(p_etudiant,v_g.id_atelier) IS NOT NULL THEN
        RAISE e_atelier_deja_actif;
    END IF;
    SELECT action_groupe(statut,places_disponibles) INTO v_stat
      FROM v_groupes WHERE id_groupe=p_groupe;
    INSERT INTO inscriptions(id_etudiant,id_groupe,statut) VALUES(p_etudiant,p_groupe,v_stat);

    p_statut:=CASE WHEN v_stat='ATTENTE' THEN 'EN_ATTENTE' ELSE v_stat END;
    EXCEPTION
        WHEN e_ferme THEN ROLLBACK TO sp_inscrire; RAISE_APPLICATION_ERROR(-20002,'Groupe fermé');
        WHEN e_double OR DUP_VAL_ON_INDEX THEN ROLLBACK TO sp_inscrire; RAISE_APPLICATION_ERROR(-20003,'Inscription déjà existante');
        WHEN e_atelier_deja_actif THEN ROLLBACK TO sp_inscrire; RAISE_APPLICATION_ERROR(-20007,'Inscription active dans un autre groupe de cet atelier');
        WHEN NO_DATA_FOUND THEN ROLLBACK TO sp_inscrire; RAISE_APPLICATION_ERROR(-20004,'Étudiant inexistant');
        WHEN OTHERS THEN ROLLBACK TO sp_inscrire; RAISE;
 END;


 PROCEDURE annuler_inscription(p_inscription IN inscriptions.id_inscription%TYPE,
                                  p_etudiant IN etudiants.id_etudiant%TYPE) IS
                                  v_gid groupes.id_groupe%TYPE; 
  v_g groupes%ROWTYPE; 
  v_i inscriptions%ROWTYPE;
  e_annulee EXCEPTION;
 BEGIN
    SAVEPOINT sp_annuler;
    SELECT id_groupe INTO v_gid FROM inscriptions WHERE id_inscription=p_inscription AND id_etudiant=p_etudiant;
    verrouiller(v_gid,v_g);
    
    SELECT * INTO v_i FROM inscriptions WHERE id_inscription=p_inscription AND id_etudiant=p_etudiant FOR UPDATE;

    IF peut_annuler(v_i.statut)=0 THEN
        RAISE e_annulee; 
    END IF;

    UPDATE inscriptions SET statut='ANNULEE' WHERE id_inscription=p_inscription;

    IF v_i.statut='CONFIRMEE' THEN 
        promouvoir(v_gid,1); 
    END IF;

    EXCEPTION 
        WHEN e_annulee THEN ROLLBACK TO sp_annuler; RAISE_APPLICATION_ERROR(-20005,'Déjà annulée');
        WHEN NO_DATA_FOUND THEN ROLLBACK TO sp_annuler; RAISE_APPLICATION_ERROR(-20006,'Inscription introuvable');
        WHEN OTHERS THEN ROLLBACK TO sp_annuler; RAISE;
 END;
END pkg_fablab_inscriptions;
/


CREATE OR REPLACE PROCEDURE inscrire_etudiant(p_etudiant IN NUMBER,p_groupe IN NUMBER,p_statut OUT VARCHAR2) AS
BEGIN pkg_fablab_inscriptions.inscrire_etudiant(p_etudiant,p_groupe,p_statut); END;
/


CREATE OR REPLACE PROCEDURE annuler_inscription(p_inscription IN NUMBER,p_etudiant IN NUMBER) AS
BEGIN pkg_fablab_inscriptions.annuler_inscription(p_inscription,p_etudiant); 
END;
/
