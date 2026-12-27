whenever oserror exit failure rollback
whenever sqlerror exit failure rollback
set define off feedback off echo off
alter session set container=XEPDB1;
create user FABLAB_WEB identified by "__PASSWORD__" quota 20M on users;
grant create session, create table, create view, create procedure, create trigger to FABLAB_WEB;
alter session set current_schema=FABLAB_WEB;
@tables.sql
@vues.sql
@procedures_inscriptions.sql
@fonctions.sql
@trigger_journalisation.sql
@sql/comptes.sql
@tests/FABLAB_demo_217655.sql
insert into comptes(email,mot_de_passe,role) values ('responsable@fablab.test','__ADMIN__','RESPONSABLE');
insert into comptes(email,mot_de_passe,role,id_etudiant)
select email,'__STUDENT__','ETUDIANT',id_etudiant from etudiants
where email in ('fab217655.3@example.invalid','fab217655.11@example.invalid','fab217655.12@example.invalid');
declare
  invalid_objects number;
  accounts number;
begin
  select count(*) into invalid_objects from all_objects where owner='FABLAB_WEB' and status='INVALID';
  select count(*) into accounts from comptes;
  if invalid_objects<>0 or accounts<>4 then raise_application_error(-20997,'Installation incomplete'); end if;
end;
/
commit;
exit
