import { spawnSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { hashPassword } from '../server/password.js';

if (existsSync('.env')) throw new Error('Le fichier .env existe déjà. La base locale est conservée.');
const databasePassword = 'Lx!' + randomBytes(12).toString('hex');
const sessionSecret = randomBytes(32).toString('hex');
const install = ['tables.sql', 'vues.sql', 'procedures_inscriptions.sql', 'fonctions.sql',
  'trigger_journalisation.sql', 'server/auth.sql', 'tests/FABLAB_demo_217655.sql']
  .map(file => readFileSync(file, 'utf8').replace(/^\uFEFF/, '')).join('\n');
const adminHash = hashPassword('FablabDemo!2026');
const studentHash = hashPassword('FablabDemo!2026');
const sql = `
whenever sqlerror exit failure rollback
set define off feedback off echo off
alter session set container=XEPDB1;
create user FABLAB_WEB identified by "${databasePassword}" quota 20M on users;
grant create session, create table, create view, create procedure, create trigger to FABLAB_WEB;
alter session set current_schema=FABLAB_WEB;
${install}
insert into comptes(email,mot_de_passe,role) values ('responsable@fablab.test','${adminHash}','RESPONSABLE');
insert into comptes(email,mot_de_passe,role,id_etudiant)
select email,'${studentHash}','ETUDIANT',id_etudiant from etudiants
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
`;
const result = spawnSync('sqlplus', ['-L', '-s', '/ as sysdba'], {
  input: sql, encoding: 'utf8', env: { ...process.env, NLS_LANG: 'AMERICAN_AMERICA.AL32UTF8' },
});
if (result.error || result.status !== 0 || /(?:ORA|SP2|PLS)-\d+/.test(result.stdout)) {
  const output = (result.stdout ?? '').replaceAll(databasePassword, '[masqué]').replaceAll(adminHash,'[masqué]').replaceAll(studentHash,'[masqué]');
  throw new Error(output.trim() || result.error?.message || 'Échec SQL*Plus.');
}
writeFileSync('.env', `DB_USER=FABLAB_WEB\nDB_PASSWORD="${databasePassword}"\nDB_CONNECT_STRING=localhost:1521/XEPDB1\nSESSION_SECRET=${sessionSecret}\nPORT=3000\nHOST=127.0.0.1\n`, { flag: 'wx' });
console.log('Schéma local FABLAB_WEB initialisé dans XEPDB1.');
