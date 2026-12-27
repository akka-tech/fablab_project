declare
  procedure creer_compte(p_nom varchar2, p_mdp varchar2) is
    n number;
  begin
    select count(*) into n from dba_users where username=p_nom;
    if n=0 then
      execute immediate 'create user '||dbms_assert.simple_sql_name(p_nom)||' identified by "'||p_mdp||'"';
    end if;
  end;
begin
  creer_compte('FABLAB_AUTH','__FABLAB_AUTH__');
  creer_compte('FABLAB_ETUDIANT','__FABLAB_ETUDIANT__');
  creer_compte('FABLAB_RESPONSABLE','__FABLAB_RESPONSABLE__');
end;
/
alter session set current_schema=FABLAB_WEB;
@vues.sql
@procedures_inscriptions.sql
@sql/roles.sql
@sql/sessions.sql
@sql/validation.sql
@sql/authentification.sql
@sql/autorisation.sql
@sql/inscriptions_web.sql
@sql/catalogue.sql
@sql/etudiant.sql
@sql/responsable.sql
@sql/verification.sql
@sql/privileges.sql
