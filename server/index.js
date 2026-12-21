import express from 'express';
import session from 'express-session';
import { rateLimit } from 'express-rate-limit';
import oracledb from 'oracledb';
import { resolve } from 'node:path';
import { existsSync } from 'node:fs';
import { hashPassword, verifyPassword } from './password.js';

const { DB_USER, DB_PASSWORD, DB_CONNECT_STRING, SESSION_SECRET, PORT = 3000, HOST = '127.0.0.1' } = process.env;
if (!DB_USER || !DB_PASSWORD || !DB_CONNECT_STRING || (SESSION_SECRET?.length ?? 0) < 32) {
  throw new Error('Renseignez DB_USER, DB_PASSWORD, DB_CONNECT_STRING et SESSION_SECRET dans .env.');
}
const pool = await oracledb.createPool({ user: DB_USER, password: DB_PASSWORD, connectString: DB_CONNECT_STRING, poolMin: 1, poolMax: 5 });
oracledb.outFormat = oracledb.OUT_FORMAT_OBJECT;
const app = express();
app.disable('x-powered-by');
app.use(express.json({ limit: '16kb' }));
app.use('/api', session({
  name: 'fablab.sid', secret: SESSION_SECRET, resave: false, saveUninitialized: false,
  cookie: { httpOnly: true, sameSite: 'strict', secure: process.env.COOKIE_SECURE === '1', maxAge: 8 * 60 * 60 * 1000 },
}));
app.use('/api', (req, res, next) => {
  res.set('Cache-Control', 'no-store');
  if (req.method !== 'GET' && !req.is('application/json')) return next(problem(415, 'Envoyez des données JSON.'));
  next();
});

function problem(status, message) {
  return Object.assign(new Error(message), { status });
}
function positive(value) {
  const number = Number(value);
  if (!Number.isSafeInteger(number) || number < 1) throw problem(400, 'Identifiant ou capacité invalide.');
  return number;
}
function clean(value, limit) {
  if (typeof value !== 'string' || !value.trim() || value.trim().length > limit) throw problem(400, 'Vérifiez les champs du formulaire.');
  return value.trim();
}
function email(value) {
  const address = clean(value, 254).toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(address)) throw problem(400, 'Adresse e-mail invalide.');
  return address;
}
function role(expected) {
  return (req, res, next) => {
    if (!req.session.user) return next(problem(401, 'Connectez-vous pour continuer.'));
    if (expected && req.session.user.role !== expected) return next(problem(403, 'Accès réservé au responsable.'));
    next();
  };
}
async function database(work, write = false) {
  const connection = await pool.getConnection();
  try {
    const result = await work(connection);
    if (write) await connection.commit();
    return result;
  } catch (error) {
    if (write) await connection.rollback();
    throw error;
  } finally {
    await connection.close();
  }
}
const query = async (connection, sql, bindings = {}) => (await connection.execute(sql, bindings)).rows;
const read = (sql, binds) => database(connection => query(connection, sql, binds));
const write = (sql, binds) => database(connection => connection.execute(sql, binds), true);

app.get('/api/session', (req, res) => res.json({ user: req.session.user ?? null }));
app.post('/api/login', rateLimit({
  windowMs: 15 * 60 * 1000, limit: 25,
  handler: (_req, res) => res.status(429).json({ error: 'Trop de tentatives. Réessayez dans quelques minutes.' }),
}), async (req, res) => {
  const login = email(req.body?.email);
  const password = req.body?.password;
  if (typeof password !== 'string' || password.length > 128) throw problem(400, 'Mot de passe invalide.');
  const [account] = await read(`
    select c.email, c.role, c.id_etudiant, c.mot_de_passe, e.prenom
      from comptes c left join etudiants e on e.id_etudiant=c.id_etudiant
     where c.email=:login`, { login });
  if (!account || !verifyPassword(password, account.MOT_DE_PASSE)) throw problem(401, 'Identifiants incorrects.');
  const user = { email: account.EMAIL, role: account.ROLE, studentId: account.ID_ETUDIANT, name: account.PRENOM ?? 'Responsable' };
  await new Promise((done, fail) => req.session.regenerate(error => error ? fail(error) : done()));
  req.session.user = user;
  res.json({ user });
});
app.post('/api/logout', (req, res, next) => req.session.destroy(error => {
  if (error) return next(error);
  res.clearCookie('fablab.sid').sendStatus(204);
}));

app.get('/api/ateliers', role(), async (_req, res) => res.json(await read(`
  select id_atelier,titre from ateliers order by titre,id_atelier`)));
app.get('/api/ateliers/:id/groupes', role(), async (req, res) => res.json(await read(`
  select id_groupe,nom_groupe,to_char(date_atelier,'YYYY-MM-DD') jour,capacite,statut,places_disponibles
  from v_groupes where id_atelier=:id order by nom_groupe`, { id: positive(req.params.id) })));

const registrationList = `
  select i.id_inscription,i.id_groupe,i.statut,a.id_atelier,a.titre,g.nom_groupe,e.prenom,e.nom,w.position,
         to_char(g.date_atelier,'YYYY-MM-DD') jour,
         to_char(i.date_demande,'DD/MM/YYYY HH24:MI') demande
    from inscriptions i join groupes g on g.id_groupe=i.id_groupe
    join ateliers a on a.id_atelier=g.id_atelier join etudiants e on e.id_etudiant=i.id_etudiant
    left join v_attente w on w.id_inscription=i.id_inscription`;
const order = ' order by a.titre,g.nom_groupe,w.position nulls last,i.date_demande,i.id_inscription';
app.get('/api/inscriptions', role('ETUDIANT'), async (req, res) => {
  res.json(await read(registrationList + ' where i.id_etudiant=:id' + order, { id: req.session.user.studentId }));
});
app.post('/api/inscriptions', role('ETUDIANT'), async (req, res) => {
  const result = await write('begin pkg_fablab_inscriptions.inscrire_etudiant(:student,:groupId,:status); end;', {
    student: req.session.user.studentId, groupId: positive(req.body?.groupId),
    status: { dir: oracledb.BIND_OUT, type: oracledb.STRING, maxSize: 20 },
  });
  res.status(201).json({ status: result.outBinds.status });
});
app.post('/api/inscriptions/:id/annuler', role('ETUDIANT'), async (req, res) => {
  await write('begin pkg_fablab_inscriptions.annuler_inscription(:id,:student); end;', {
    id: positive(req.params.id), student: req.session.user.studentId,
  });
  res.sendStatus(204);
});

app.use('/api/admin', role('RESPONSABLE'));
app.get('/api/admin/inscriptions', async (_req, res) => res.json(await read(registrationList + order)));
app.get('/api/admin/groupes', async (_req, res) => res.json(await read(`
  select g.id_atelier,g.id_groupe,a.titre,g.nom_groupe,to_char(g.date_atelier,'YYYY-MM-DD') jour,g.capacite,g.statut,g.places_disponibles,
     (select count(*) from inscriptions i where i.id_groupe=g.id_groupe and i.statut='ATTENTE') attente,
     (select count(*) from inscriptions i where i.id_groupe=g.id_groupe) demandes
    from v_groupes g join ateliers a on a.id_atelier=g.id_atelier order by a.titre,g.nom_groupe`)));
app.post('/api/admin/ateliers', async (req, res) => {
  await write('insert into ateliers(titre) values(:title)', { title: clean(req.body?.title, 200) });
  res.status(201).end();
});
app.patch('/api/admin/ateliers/:id', async (req, res) => {
  const result = await write('update ateliers set titre=:title where id_atelier=:id', { title: clean(req.body?.title, 200), id: positive(req.params.id) });
  if (!result.rowsAffected) throw problem(404, 'Atelier introuvable.');
  res.sendStatus(204);
});
app.delete('/api/admin/ateliers/:id', async (req, res) => {
  const id = positive(req.params.id);
  await database(async connection => {
    const rows = await query(connection, 'select id_atelier from ateliers where id_atelier=:id for update', { id });
    if (!rows.length) throw problem(404, 'Atelier introuvable.');
    await connection.execute('delete from groupes where id_atelier=:id', { id });
    await connection.execute('delete from ateliers where id_atelier=:id', { id });
  }, true);
  res.sendStatus(204);
});
app.patch('/api/admin/groupes/:id', async (req, res) => {
  const id = positive(req.params.id);
  const capacity = positive(req.body?.capacity);
  const { status, day } = req.body ?? {};
  const date = new Date(day + 'T00:00:00Z');
  if (typeof day !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(day) || Number.isNaN(+date)
      || date.toISOString().slice(0, 10) !== day || date.getUTCDay() !== 6
      || !['OUVERT', 'FERME'].includes(status) || capacity > 999999) throw problem(400, 'Choisissez un samedi, une capacité valide et un statut.');
  await database(async connection => {
    const [group] = await query(connection, 'select capacite from groupes where id_groupe=:id for update', { id });
    if (!group) throw problem(404, 'Groupe introuvable.');
    const [{ SEATS }] = await query(connection, "select count(*) seats from inscriptions where id_groupe=:id and statut='CONFIRMEE'", { id });
    if (capacity < SEATS) throw problem(409, 'La capacité est inférieure au nombre de places déjà confirmées.');
    await connection.execute("update groupes set date_atelier=to_date(:day,'YYYY-MM-DD'),capacite=:capacity,statut=:status where id_groupe=:id", { day, capacity, status, id });
    if (capacity > group.CAPACITE) {
      await connection.execute(`update inscriptions set statut='CONFIRMEE' where id_inscription in
        (select id_inscription from v_attente where id_groupe=:id and position<=:vacant)`, { id, vacant: capacity - SEATS });
    }
  }, true);
  res.sendStatus(204);
});
app.get('/api/admin/etudiants', async (_req, res) => res.json(await read('select id_etudiant,prenom,nom,email,filiere from etudiants order by nom,prenom')));
app.post('/api/admin/etudiants', async (req, res) => {
  const { name, firstName, email: address, programme, password } = req.body ?? {};
  const login = email(address);
  if (typeof password !== 'string' || password.length < 10 || password.length > 128) throw problem(400, 'Utilisez un mot de passe de 10 à 128 caractères.');
  const hash = hashPassword(password);
  await database(async connection => {
    const row = await connection.execute(`insert into etudiants(nom,prenom,email,filiere)
      values(:name,:firstName,:login,:programme) returning id_etudiant into :id`, {
      name: clean(name, 80), firstName: clean(firstName, 80), login, programme: clean(programme, 100),
      id: { dir: oracledb.BIND_OUT, type: oracledb.NUMBER },
    });
    await connection.execute("insert into comptes(email,mot_de_passe,role,id_etudiant) values(:login,:hash,'ETUDIANT',:id)", { login, hash, id: row.outBinds.id[0] });
  }, true);
  res.status(201).end();
});

app.patch('/api/admin/etudiants/:id', async (req, res) => {
  const { name, firstName, programme } = req.body ?? {};
  const result = await write('update etudiants set nom=:name, prenom=:firstName, filiere=:programme where id_etudiant=:id', {
    name: clean(name, 80), firstName: clean(firstName, 80), programme: clean(programme, 100), id: positive(req.params.id),
  });
  if (!result.rowsAffected) throw problem(404, 'Étudiant introuvable.');
  res.sendStatus(204);
});

app.use('/api', (_req, _res, next) => next(problem(404, 'Action introuvable.')));
if (existsSync(resolve('dist/index.html'))) {
  app.use(express.static(resolve('dist')));
  app.get(/.*/, (_req, res) => res.sendFile(resolve('dist/index.html')));
}
const oracleErrors = {
  1: [409, 'Cette entrée existe déjà.'],
  2292: [409, 'Cet atelier a des inscriptions et ne peut pas être supprimé.'],
  20001: [404, 'Groupe introuvable.'],
  20002: [409, 'Les inscriptions pour ce groupe sont closes.'],
  20003: [409, 'Vous avez déjà une inscription pour ce groupe. Consultez Mes inscriptions.'],
  20004: [404, 'Étudiant introuvable.'],
  20005: [409, 'Cette inscription est déjà annulée.'],
  20006: [404, 'Inscription introuvable.'],
  20007: [409, 'Vous avez déjà une inscription active pour cet atelier. Désistez-vous dans Mes inscriptions pour choisir un autre groupe.'],
};
app.use((error, _req, res, _next) => {
  const known = oracleErrors[error.errorNum];
  const status = known?.[0] ?? error.status ?? 500;
  if (status >= 500) console.error(error);
  res.status(status).json({ error: known?.[1] ?? (status < 500 ? error.message : 'Une erreur est survenue. Réessayez plus tard.') });
});
app.listen(Number(PORT), HOST, () => console.log(`FABLAB · http://${HOST}:${PORT}`));
