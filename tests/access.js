import { spawn } from 'node:child_process';
import { once } from 'node:events';
import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import oracledb from 'oracledb';
import { hashPassword } from '../server/password.js';

const base = 'http://127.0.0.1:3098/api';
const server = spawn(process.execPath, ['--env-file=.env', 'server/index.js'], {
  env: { ...process.env, PORT: '3098' }, stdio: ['ignore', 'pipe', 'inherit'],
});
async function request(cookie, path, expected, method = 'GET', body) {
  const response = await fetch(base + path, {
    method, headers: { cookie, 'Content-Type': 'application/json' }, body: JSON.stringify(body),
  });
  assert.equal(response.status, expected, method + ' ' + path + ' returned ' + response.status);
  return response;
}
async function login(email) {
  const response = await request('', '/login', 200, 'POST', {email,password:'FablabDemo!2026'});
  return response.headers.get('set-cookie').split(';')[0];
}
async function connect(name) {
  return oracledb.getConnection({
    user:'FABLAB_' + name, password:process.env['DB_' + name + '_PASSWORD'],
    connectString:process.env.DB_CONNECT_STRING,
  });
}
try {
  await once(server.stdout, 'data');
  const student = await login('fab217655.3@example.invalid');
  const manager = await login('responsable@fablab.test');
  try {
    await request('', '/admin/groupes', 401);
    await request('', '/login', 401, 'POST', {email:'fab217655.3@example.invalid',password:'incorrect'});
    assert.equal((await (await request(student,'/session',200)).json()).user.role,'ETUDIANT');
    for (const path of ['/admin/groupes','/admin/inscriptions','/admin/etudiants']) {
      await request(student, path, 403);
      await request(manager, path, 200);
    }
    await request(student, '/admin/ateliers', 403, 'POST', {title:'Access test'});
    await request(manager, '/inscriptions', 403);
    const personal = await (await request(student, '/inscriptions', 200)).json();
    assert.ok(personal.length && personal.every(row => row.PRENOM === 'Imane'));
    const all = await (await request(manager, '/admin/inscriptions', 200)).json();
    const other = all.find(row => !personal.some(own => own.ID_INSCRIPTION === row.ID_INSCRIPTION));
    await request(student, '/inscriptions/'+other.ID_INSCRIPTION+'/annuler', 404, 'POST', {});
    for (const cookie of [student,manager]) {
      const [workshop] = await (await request(cookie,'/ateliers',200)).json();
      const groups = await (await request(cookie,'/ateliers/'+workshop.ID_ATELIER+'/groupes',200)).json();
      assert.equal(groups.length, 3);
    }
    await request(manager,'/admin/ateliers',400,'POST',{title:'   '});
    await request(manager,'/admin/ateliers',400,'POST',{title:'X'.repeat(201)});
    await request('', '/login',400,'POST',{email:'invalid',password:'test'});
    const title='Verification '+Date.now();
    await request(manager,'/admin/ateliers',201,'POST',{title});
    const workshop=(await (await request(manager,'/ateliers',200)).json()).find(row=>row.TITRE===title);
    const path='/admin/ateliers/'+workshop.ID_ATELIER;
    try {
      await request(manager,path,204,'PATCH',{title:title+' bis'});
      const [group]=await (await request(student,'/ateliers/'+workshop.ID_ATELIER+'/groupes',200)).json();
      await request(manager,'/admin/groupes/'+group.ID_GROUPE,204,'PATCH',{capacity:2,status:'FERME',day:group.JOUR});
      await request(student,'/inscriptions',409,'POST',{groupId:group.ID_GROUPE});
    } finally {
      await request(manager,path,204,'DELETE',{});
    }
    console.log('PASS API: role isolation, personal rows, ownership, workshop CRUD and closure');
  } finally {
    for (const cookie of [student,manager]) {
      await request(cookie,'/logout',204,'POST',{});
      await request(cookie,'/ateliers',401);
    }
  }
  for (const name of ['ETUDIANT','RESPONSABLE']) {
    const db = await connect(name);
    try {
      assert.deepEqual((await db.execute('select role from session_roles')).rows,[['FABLAB_R_'+name]]);
      for (const table of ['COMPTES','SESSIONS_WEB','INSCRIPTIONS','ETUDIANTS','ATELIERS']) {
        await assert.rejects(db.execute('select * from fablab_web.'+table+' where 1=0'),{errorNum:942});
      }
      const wrong = name==='ETUDIANT' ? 'espace_responsable.supprimer_atelier' : 'espace_etudiant.annuler';
      const own = name==='ETUDIANT' ? 'espace_etudiant.annuler' : 'espace_responsable.supprimer_atelier';
      await assert.rejects(db.execute('begin fablab_web.'+wrong+'(:token,-1); end;', {token:'invalid'}), /PLS-00201/);
      await assert.rejects(db.execute('begin fablab_web.'+own+'(:token,-1); end;', {token:'invalid'}), {errorNum:20011});
      await assert.rejects(db.execute('begin fablab_web.pkg_fablab_inscriptions.supprimer_atelier(-1); end;'), /PLS-00201/);
      console.log('PASS Oracle',name,'grants, private tables, forbidden packages and invalid token');
    } finally { await db.close(); }
  }
  const auth = await connect('AUTH');
  const token = randomBytes(32).toString('hex');
  try {
    const email = 'fab217655.3@example.invalid';
    const salt = { dir: oracledb.BIND_OUT, type: oracledb.STRING, maxSize: 32 };
    const result = await auth.execute('begin fablab_web.sel_connexion(:email,:salt); end;', {email,salt});
    const hash = hashPassword('FablabDemo!2026',result.outBinds.salt);
    const rowsOut = { dir: oracledb.BIND_OUT, type: oracledb.CURSOR };
    const session = await auth.execute('begin fablab_web.ouvrir_session(:token,:email,:hash,:rowsOut); end;',
      {token,email,hash,rowsOut}, {autoCommit:true});
    await session.outBinds.rowsOut.close();
    const admin = await connect('RESPONSABLE');
    try {
      await assert.rejects(admin.execute('begin fablab_web.espace_responsable.supprimer_atelier(:token,-1); end;',
        {token}), {errorNum:20011});
    } finally { await admin.close(); }
    const learner = await connect('ETUDIANT');
    try {
      const cancel = () => learner.execute('begin fablab_web.espace_etudiant.annuler(:token,-1); end;', {token});
      await assert.rejects(cancel(), {errorNum:20006});
      await auth.execute('begin fablab_web.fermer_session(:token); end;', {token}, {autoCommit:true});
      await assert.rejects(cancel(), {errorNum:20011});
      console.log('PASS Oracle: wrong role and revoked token rejected');
    } finally { await learner.close(); }
  } finally {
    await auth.execute('begin fablab_web.fermer_session(:token); end;', {token}, {autoCommit:true});
    await auth.close();
  }
} finally {
  server.kill();
}
