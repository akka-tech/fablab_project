-- Seul le service de connexion peut associer un jeton de session à un compte.
declare
  n number;
begin
  select count(*) into n from all_tables where owner='FABLAB_WEB' and table_name='SESSIONS_WEB';
  if n=0 then
    execute immediate 'create table sessions_web (
      jeton varchar2(64) primary key,
      email varchar2(254) not null references comptes(email) on delete cascade,
      expiration timestamp with time zone not null
    )';
  end if;
end;
/
