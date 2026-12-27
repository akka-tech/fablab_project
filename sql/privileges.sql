-- Retirer les anciens droits de lecture lors d'une mise à jour.
begin
  for droit in (
    select table_name,grantee from dba_tab_privs
    where owner='FABLAB_WEB' and privilege='SELECT'
      and ((table_name='V_CONNEXION' and grantee='FABLAB_AUTH')
        or (table_name='ATELIERS' and grantee in ('FABLAB_R_ETUDIANT','FABLAB_R_RESPONSABLE')))
  ) loop
    execute immediate 'revoke select on FABLAB_WEB.'||droit.table_name||' from '||droit.grantee;
  end loop;
end;
/
grant execute on FABLAB_WEB.sel_connexion to FABLAB_AUTH;
grant execute on FABLAB_WEB.session_web to FABLAB_AUTH;
grant execute on FABLAB_WEB.ouvrir_session to FABLAB_AUTH;
grant execute on FABLAB_WEB.fermer_session to FABLAB_AUTH;
grant execute on FABLAB_WEB.groupes_atelier to FABLAB_R_ETUDIANT, FABLAB_R_RESPONSABLE;
grant execute on FABLAB_WEB.liste_ateliers to FABLAB_R_ETUDIANT, FABLAB_R_RESPONSABLE;
grant execute on FABLAB_WEB.espace_etudiant to FABLAB_R_ETUDIANT;
grant execute on FABLAB_WEB.espace_responsable to FABLAB_R_RESPONSABLE;
grant FABLAB_R_ETUDIANT to FABLAB_ETUDIANT;
grant FABLAB_R_RESPONSABLE to FABLAB_RESPONSABLE;
grant create session to FABLAB_AUTH, FABLAB_ETUDIANT, FABLAB_RESPONSABLE;
