set heading off pagesize 0
  select username from dba_users where username in ('FABLAB_AUTH','FABLAB_ETUDIANT','FABLAB_RESPONSABLE')
  union all select role from dba_roles where role in ('FABLAB_R_ETUDIANT','FABLAB_R_RESPONSABLE');
