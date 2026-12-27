import { randomBytes } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { appendFileSync, readFileSync } from 'node:fs';
import { parseEnv } from 'node:util';

const config = parseEnv(readFileSync('.env', 'utf8'));
if (config.DB_USER !== 'FABLAB_WEB' || !/^(localhost|127\.0\.0\.1):1521\/XEPDB1$/i.test(config.DB_CONNECT_STRING)) {
  throw new Error('Installation réservée au schéma local FABLAB_WEB de XEPDB1.');
}

const accounts = ['AUTH', 'ETUDIANT', 'RESPONSABLE'];
const credentials = accounts.map(name => {
  const key = 'DB_' + name + '_PASSWORD';
  const password = config[key] || 'Fx!' + randomBytes(12).toString('hex');
  if (!/^[A-Za-z0-9!_#$]{12,30}$/.test(password)) throw new Error('Format incorrect pour ' + key);
  return { key, password, user: 'FABLAB_' + name };
});

function execute(sql) {
  const result = spawnSync('sqlplus', ['-L', '-s', '/ as sysdba'], {
    input: '@sql/connexion_xe.sql\n' + sql + '\nexit\n',
    encoding: 'utf8', env: { ...process.env, NLS_LANG: 'AMERICAN_AMERICA.AL32UTF8' },
  });
  let output = result.stdout ?? '';
  for (const {password} of credentials) output = output.replaceAll(password, '[masqué]');
  if (result.error || result.status !== 0 || /(?:ORA|SP2|PLS)-\d+/.test(output)) {
    throw new Error(output.trim() || result.error?.message || 'Échec SQL*Plus');
  }
  return output;
}

const existing = execute('@sql/inventaire.sql').split(/\s+/);
const missing = credentials.filter(({key}) => !config[key]);
if (missing.length && existing.some(name => name.startsWith('FABLAB_'))) {
  throw new Error('Des comptes ou rôles existent déjà. Restaurez le fichier .env de cette installation.');
}
// Conserver les secrets avant les DDL Oracle pour permettre une reprise après interruption.
if (missing.length) {
  appendFileSync('.env', '\n' + missing.map(({key,password}) => key + '=' + password).join('\n') + '\n');
}
let installation = readFileSync('sql/acces.sql', 'utf8');
for (const {user,password} of credentials) {
  installation = installation.replace('__' + user + '__', password);
}
execute(installation);
console.log('Accès Oracle installés pour les espaces étudiant et responsable.');
