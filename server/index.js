import { randomBytes } from 'node:crypto';
import express from 'express';
import session from 'express-session';
import { rateLimit } from 'express-rate-limit';
import { auth, list, write, textOut } from './oracle.js';
import { resolve } from 'node:path';
import { existsSync } from 'node:fs';
import { hashPassword } from './password.js';

const { DB_CONNECT_STRING, SESSION_SECRET, PORT = 3000, HOST = '127.0.0.1' } = process.env;
if (!DB_CONNECT_STRING || (SESSION_SECRET?.length ?? 0) < 32) {
  throw new Error('Renseignez DB_CONNECT_STRING et SESSION_SECRET dans .env.');
}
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
function text(value) {
  if (value != null && typeof value !== 'string') throw problem(400, 'Format texte attendu.');
  return value ?? null;
}
async function revokeSession(token) {
  if (token) await auth('fermer_session', { token });
}

app.get('/api/session', async (req, res) => {
  const token = req.session.token;
  const [user] = token ? await auth('session_web', { token }, true) : [];
  res.json({ user: user ?? null });
});
app.post('/api/login', rateLimit({
  windowMs: 15 * 60 * 1000, limit: 25,
  handler: (_req, res) => res.status(429).json({ error: 'Trop de tentatives. Réessayez dans quelques minutes.' }),
}), async (req, res) => {
  const login = text(req.body?.email);
  const password = req.body?.password;
  if (typeof password !== 'string' || password.length > 128) throw problem(400, 'Mot de passe invalide.');
  const { salt } = await auth('sel_connexion', { login, salt: textOut });
  const token = randomBytes(32).toString('hex');
  const [user] = await auth('ouvrir_session', { token, login, hash: hashPassword(password, salt) }, true);
  await revokeSession(req.session.token);
  await new Promise((done, fail) => req.session.regenerate(error => error ? fail(error) : done()));
  req.session.token = token;
  req.session.user = user;
  res.json({ user });
});
app.post('/api/logout', async (req, res) => {
  await revokeSession(req.session.token);
  await new Promise((done, fail) => req.session.destroy(error => error ? fail(error) : done()));
  res.clearCookie('fablab.sid').sendStatus(204);
});

app.use('/api', (req, res, next) => {
  if (!req.session.user?.role || !req.session.token) return next(problem(401, 'Connectez-vous pour continuer.'));
  next();
});

app.get('/api/ateliers', async (req, res) => {
  res.json(await list(req, 'liste_ateliers'));
});
app.get('/api/ateliers/:id/groupes', async (req, res) => {
  res.json(await list(req, 'groupes_atelier',
    { id: positive(req.params.id) }));
});
app.get('/api/inscriptions', async (req, res) => {
  res.json(await list(req, 'espace_etudiant.mes_inscriptions'));
});
app.post('/api/inscriptions', async (req, res) => {
  const result = await write(req, 'espace_etudiant.inscrire', {
    groupId: positive(req.body?.groupId),
    status: textOut,
  });
  res.status(201).json({ status: result.status });
});
app.post('/api/inscriptions/:id/annuler', async (req, res) => {
  await write(req, 'espace_etudiant.annuler', { id: positive(req.params.id) });
  res.sendStatus(204);
});

app.get('/api/admin/inscriptions', async (req, res) => {
  res.json(await list(req, 'espace_responsable.inscriptions_ateliers'));
});
app.get('/api/admin/groupes', async (req, res) => {
  res.json(await list(req, 'espace_responsable.groupes_ateliers'));
});
app.post('/api/admin/ateliers', async (req, res) => {
  await write(req, 'espace_responsable.ajouter_atelier',
    { title: text(req.body?.title) });
  res.status(201).end();
});
app.patch('/api/admin/ateliers/:id', async (req, res) => {
  await write(req, 'espace_responsable.modifier_atelier',
    { id: positive(req.params.id), title: text(req.body?.title) });
  res.sendStatus(204);
});
app.delete('/api/admin/ateliers/:id', async (req, res) => {
  await write(req, 'espace_responsable.supprimer_atelier',
    { id: positive(req.params.id) });
  res.sendStatus(204);
});
app.patch('/api/admin/groupes/:id', async (req, res) => {
  const { day, capacity, status } = req.body ?? {};
  const number = typeof capacity === 'string' ? Number(capacity) : capacity;
  if (!Number.isFinite(number)) throw problem(400, 'Format numérique invalide.');
  await write(req, 'espace_responsable.modifier_groupe', {
    id: positive(req.params.id), day: text(day), capacity: number, status: text(status),
  });
  res.sendStatus(204);
});
app.get('/api/admin/etudiants', async (req, res) => {
  res.json(await list(req, 'espace_responsable.liste_etudiants'));
});
app.post('/api/admin/etudiants', async (req, res) => {
  const { name, firstName, email: address, programme, password } = req.body ?? {};
  const login = text(address);
  if (typeof password !== 'string' || password.length < 10 || password.length > 128) throw problem(400, 'Utilisez un mot de passe de 10 à 128 caractères.');
  await write(req, 'espace_responsable.ajouter_etudiant', {
    name: text(name), firstName: text(firstName), login,
    programme: text(programme), hash: hashPassword(password),
  });
  res.status(201).end();
});
app.patch('/api/admin/etudiants/:id', async (req, res) => {
  const { name, firstName, programme } = req.body ?? {};
  await write(req, 'espace_responsable.modifier_etudiant', {
    id: positive(req.params.id), name: text(name), firstName: text(firstName), programme: text(programme),
  });
  res.sendStatus(204);
});

app.use('/api', (_req, _res, next) => next(problem(404, 'Action introuvable.')));
if (existsSync(resolve('dist/index.html'))) {
  app.use(express.static(resolve('dist')));
  app.get(/.*/, (_req, res) => res.sendFile(resolve('dist/index.html')));
}
const oracleErrors = {
  1: [409, 'Cette entrée existe déjà.'],
  1031: [403, 'Accès refusé.'],
  20013: [400, 'Champ vide ou trop long.'],
  20014: [400, 'Adresse e-mail invalide.'],
  20012: [401, 'Identifiants incorrects.'],
  20011: [403, 'Accès refusé.'],
  2292: [409, 'Cet atelier a des inscriptions et ne peut pas être supprimé.'],
  20001: [404, 'Groupe introuvable.'],
  20002: [409, 'Les inscriptions pour ce groupe sont closes.'],
  20003: [409, 'Vous avez déjà une inscription pour ce groupe. Consultez Mes inscriptions.'],
  20004: [404, 'Étudiant introuvable.'],
  20005: [409, 'Cette inscription est déjà annulée.'],
  20006: [404, 'Inscription introuvable.'],
  20008: [400, 'Choisissez un samedi, une capacité valide et un statut.'],
  20009: [409, 'La capacité est inférieure au nombre de places déjà confirmées.'],
  20010: [404, 'Atelier introuvable.'],
  20007: [409, 'Vous avez déjà une inscription active pour cet atelier. Désistez-vous dans Mes inscriptions pour choisir un autre groupe.'],
};
app.use((error, _req, res, _next) => {
  if (error.errorNum === 6550 && error.message.includes('PLS-00201')) {
    return res.status(403).json({ error: 'Accès refusé.' });
  }
  const known = oracleErrors[error.errorNum];
  const status = known?.[0] ?? error.status ?? 500;
  if (status >= 500) console.error(error);
  res.status(status).json({ error: known?.[1] ?? (status < 500 ? error.message : 'Une erreur est survenue. Réessayez plus tard.') });
});
app.listen(Number(PORT), HOST, () => console.log(`FABLAB · http://${HOST}:${PORT}`));
