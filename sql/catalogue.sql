create or replace procedure liste_ateliers(p_jeton varchar2,p_rows out sys_refcursor) authid definer is
  v_id number := verifier_acces(p_jeton,null);
begin
  open p_rows for select id_atelier,titre from ateliers order by titre,id_atelier;
end;
/

create or replace procedure groupes_atelier(p_jeton varchar2,p_atelier number,p_rows out sys_refcursor) authid definer is
  v_id number := verifier_acces(p_jeton,null);
begin
    open p_rows for
      select g.id_groupe,g.nom_groupe,to_char(g.date_atelier,'YYYY-MM-DD') jour,
             g.capacite,g.statut,g.places_disponibles,g.confirmes,i.statut inscription,
             pkg_fablab_inscriptions.groupe_actif(v_id,g.id_atelier) groupe_actif,
             pkg_fablab_inscriptions.action_groupe(g.statut,g.places_disponibles) action_groupe
        from v_groupes g left join inscriptions i on i.id_groupe=g.id_groupe and i.id_etudiant=v_id
       where g.id_atelier=p_atelier order by g.nom_groupe;
end;
/
