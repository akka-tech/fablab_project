create or replace package espace_responsable authid definer as
  procedure inscriptions_ateliers(p_jeton varchar2,p_rows out sys_refcursor);
  procedure groupes_ateliers(p_jeton varchar2,p_rows out sys_refcursor);
  procedure ajouter_atelier(p_jeton varchar2,p_titre varchar2);
  procedure modifier_atelier(p_jeton varchar2,p_id number,p_titre varchar2);
  procedure supprimer_atelier(p_jeton varchar2,p_id number);
  procedure modifier_groupe(p_jeton varchar2,p_id number,p_jour varchar2,p_capacite number,p_statut varchar2);
  procedure liste_etudiants(p_jeton varchar2,p_rows out sys_refcursor);
  procedure ajouter_etudiant(p_jeton varchar2,p_nom varchar2,p_prenom varchar2,p_email varchar2,p_filiere varchar2,p_hash varchar2);
  procedure modifier_etudiant(p_jeton varchar2,p_id number,p_nom varchar2,p_prenom varchar2,p_filiere varchar2);
end;
/
create or replace package body espace_responsable as
  procedure autoriser(p_jeton varchar2) is
    v_id number;
  begin
    v_id := verifier_acces(p_jeton,'RESPONSABLE');
  end;
  procedure inscriptions_ateliers(p_jeton varchar2,p_rows out sys_refcursor) is
  begin
    autoriser(p_jeton);
    open p_rows for
      select id_inscription,id_groupe,statut,id_atelier,titre,nom_groupe,prenom,nom,
             position,peut_annuler,jour,demande
        from v_inscriptions_web
       order by titre,nom_groupe,position nulls last,date_demande,id_inscription;
  end;
  procedure groupes_ateliers(p_jeton varchar2,p_rows out sys_refcursor) is
  begin
    autoriser(p_jeton);
    open p_rows for
      select g.id_atelier,g.id_groupe,a.titre,g.nom_groupe,to_char(g.date_atelier,'YYYY-MM-DD') jour,
             g.capacite,g.statut,g.places_disponibles,g.confirmes,g.taux,g.attente,g.demandes,g.demandes_atelier
        from v_groupes g join ateliers a on a.id_atelier=g.id_atelier order by a.titre,g.nom_groupe;
  end;
  procedure ajouter_atelier(p_jeton varchar2,p_titre varchar2) is
  begin
    autoriser(p_jeton);
    insert into ateliers(titre) values(champ_requis(p_titre,200));
  end;
  procedure modifier_atelier(p_jeton varchar2,p_id number,p_titre varchar2) is
  begin
    autoriser(p_jeton);
    update ateliers set titre=champ_requis(p_titre,200) where id_atelier=p_id;
    if sql%rowcount=0 then raise_application_error(-20010,'Atelier introuvable'); end if;
  end;
  procedure supprimer_atelier(p_jeton varchar2,p_id number) is
  begin
    autoriser(p_jeton);
    pkg_fablab_inscriptions.supprimer_atelier(p_id);
  end;
  procedure modifier_groupe(p_jeton varchar2,p_id number,p_jour varchar2,p_capacite number,p_statut varchar2) is
  begin
    autoriser(p_jeton);
    pkg_fablab_inscriptions.modifier_groupe(p_id,p_jour,p_capacite,p_statut);
  end;
  procedure liste_etudiants(p_jeton varchar2,p_rows out sys_refcursor) is
  begin
    autoriser(p_jeton);
    open p_rows for select id_etudiant,prenom,nom,email,filiere from etudiants order by nom,prenom;
  end;
  procedure ajouter_etudiant(p_jeton varchar2,p_nom varchar2,p_prenom varchar2,p_email varchar2,p_filiere varchar2,p_hash varchar2) is
    v_id number;
  begin
    autoriser(p_jeton);
    insert into etudiants(nom,prenom,email,filiere) values(champ_requis(p_nom,80),champ_requis(p_prenom,80),courriel(p_email),champ_requis(p_filiere,100))
      returning id_etudiant into v_id;
    insert into comptes(email,mot_de_passe,role,id_etudiant) values(courriel(p_email),p_hash,'ETUDIANT',v_id);
  end;
  procedure modifier_etudiant(p_jeton varchar2,p_id number,p_nom varchar2,p_prenom varchar2,p_filiere varchar2) is
  begin
    autoriser(p_jeton);
    update etudiants set nom=champ_requis(p_nom,80),prenom=champ_requis(p_prenom,80),filiere=champ_requis(p_filiere,100) where id_etudiant=p_id;
    if sql%rowcount=0 then raise_application_error(-20004,'Etudiant introuvable'); end if;
  end;
end;
/
