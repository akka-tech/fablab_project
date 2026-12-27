import { spawnSync } from 'node:child_process';
import { randomBytes } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { hashPassword } from '../server/password.js';

if (existsSync('.env')) throw new Error('Le fichier .env existe déjà. La base locale est conservée.');
const databasePassword = 'Lx!' + randomBytes(12).toString('hex');
const sessionSecret = randomBytes(32).toString('hex');
const adminHash = hashPassword('FablabDemo!2026');
const studentHash = hashPassword('FablabDemo!2026');
const sql = readFileSync('sql/installation.sql', 'utf8')
  .replace('__PASSWORD__', databasePassword)
  .replace('__ADMIN__', adminHash)
  .replace('__STUDENT__', studentHash);
const result = spawnSync('sqlplus', ['-L', '-s', '/ as sysdba'], {
  input: sql, encoding: 'utf8', env: { ...process.env, NLS_LANG: 'AMERICAN_AMERICA.AL32UTF8' },
});
if (result.error || result.status !== 0 || /(?:ORA|SP2|PLS)-\d+/.test(result.stdout)) {
  const output = (result.stdout ?? '').replaceAll(databasePassword, '[masqué]').replaceAll(adminHash,'[masqué]').replaceAll(studentHash,'[masqué]');
  throw new Error(output.trim() || result.error?.message || 'Échec SQL*Plus.');
}
writeFileSync('.env', `DB_USER=FABLAB_WEB\nDB_PASSWORD="${databasePassword}"\nDB_CONNECT_STRING=localhost:1521/XEPDB1\nSESSION_SECRET=${sessionSecret}\nPORT=3000\nHOST=127.0.0.1\n`, { flag: 'wx' });
console.log('Schéma local FABLAB_WEB initialisé dans XEPDB1.');
