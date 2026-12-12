-- Tests non destructifs des données initiales, à exécuter avant le test concurrent.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
DECLARE
 v_s VARCHAR2(20); v_a NUMBER; v_b NUMBER; v_c NUMBER; v_n NUMBER;
 PROCEDURE verifier(p_ok BOOLEAN,p_msg VARCHAR2) IS
 BEGIN
  IF p_ok IS NULL OR NOT p_ok THEN RAISE_APPLICATION_ERROR(-20999,p_msg); END IF;
  DBMS_OUTPUT.PUT_LINE('OK : '||p_msg);
 END;
BEGIN
 inscrire_etudiant(101,1011,v_s); verifier(v_s='CONFIRMEE','première demande confirmée');
 inscrire_etudiant(102,1011,v_s); verifier(v_s='EN_ATTENTE','deuxième demande en attente');
 inscrire_etudiant(103,1011,v_s); verifier(v_s='EN_ATTENTE','troisième demande en attente');
 SELECT id_inscription INTO v_a FROM inscriptions WHERE id_etudiant=101 AND id_groupe=1011;
 SELECT id_inscription INTO v_b FROM inscriptions WHERE id_etudiant=102 AND id_groupe=1011;
 SELECT id_inscription INTO v_c FROM inscriptions WHERE id_etudiant=103 AND id_groupe=1011;
 verifier(position_attente(v_b)=1 AND position_attente(v_c)=2,'ordre FIFO');
 BEGIN
  inscrire_etudiant(101,1011,v_s);
  RAISE_APPLICATION_ERROR(-20999,'Double inscription acceptée');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-20003 THEN RAISE; END IF;
 END;
 annuler_inscription(v_a,101);
 SELECT COUNT(*) INTO v_n FROM inscriptions WHERE id_inscription=v_b AND statut='CONFIRMEE';
 verifier(v_n=1,'promotion automatique');
 verifier(position_attente(v_c)=1,'recalcul de position');
 verifier(places_disponibles(1011)=0,'capacité respectée');
 SELECT COUNT(*) INTO v_n FROM historique_inscriptions WHERE id_inscription=v_b AND operation='PROMOTION';
 verifier(v_n=1,'journalisation promotion');
 BEGIN
  inscrire_etudiant(101,1011,v_s);
  RAISE_APPLICATION_ERROR(-20999,'Réinscription acceptée');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-20003 THEN RAISE; END IF;
 END;
 -- Prépare l’état FERME pour tester son traitement par inscrire_etudiant.
 UPDATE groupes SET statut='FERME' WHERE id_groupe=1011;
 BEGIN
  inscrire_etudiant(104,1011,v_s);
  RAISE_APPLICATION_ERROR(-20999,'Groupe fermé accepté');
 EXCEPTION WHEN OTHERS THEN IF SQLCODE<>-20002 THEN RAISE; END IF;
 END;
 ROLLBACK;
 DBMS_OUTPUT.PUT_LINE('Tests terminés ; données restaurées par ROLLBACK.');
EXCEPTION WHEN OTHERS THEN ROLLBACK; RAISE;
END;
/
