create or replace package espace_etudiant authid definer as
  procedure mes_inscriptions(p_jeton varchar2,p_rows out sys_refcursor);
  procedure inscrire(p_jeton varchar2,p_groupe number,p_statut out varchar2);
  procedure annuler(p_jeton varchar2,p_inscription number);
end;
/
create or replace package body espace_etudiant as
  procedure mes_inscriptions(p_jeton varchar2,p_rows out sys_refcursor) is
    v_id number := verifier_acces(p_jeton,'ETUDIANT');
  begin
    open p_rows for
      select id_inscription,id_groupe,statut,id_atelier,titre,nom_groupe,prenom,nom,
             position,peut_annuler,jour,demande
        from v_inscriptions_web where id_etudiant=v_id
       order by titre,nom_groupe,position nulls last,date_demande,id_inscription;
  end;
  procedure inscrire(p_jeton varchar2,p_groupe number,p_statut out varchar2) is
  begin
    pkg_fablab_inscriptions.inscrire_etudiant(verifier_acces(p_jeton,'ETUDIANT'),p_groupe,p_statut);
  end;
  procedure annuler(p_jeton varchar2,p_inscription number) is
  begin
    pkg_fablab_inscriptions.annuler_inscription(p_inscription,verifier_acces(p_jeton,'ETUDIANT'));
  end;
end;
/
