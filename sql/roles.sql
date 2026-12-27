declare
  n number;
begin
  select count(*) into n from dba_roles where role='FABLAB_R_ETUDIANT';
  if n=0 then execute immediate 'create role FABLAB_R_ETUDIANT'; end if;
  select count(*) into n from dba_roles where role='FABLAB_R_RESPONSABLE';
  if n=0 then execute immediate 'create role FABLAB_R_RESPONSABLE'; end if;
end;
/
