import oracledb from 'oracledb';

const { DB_CONNECT_STRING } = process.env;
async function createPool(name) {
  const password = process.env['DB_' + name + '_PASSWORD'];
  if (!password) throw new Error('Identifiants Oracle manquants. Exécutez npm run db:access.');
  return oracledb.createPool({
    user: 'FABLAB_' + name, password, connectString: DB_CONNECT_STRING, poolMin: 0, poolMax: 5,
  });
}
const authPool = await createPool('AUTH');
const pools = {
  ETUDIANT: await createPool('ETUDIANT'),
  RESPONSABLE: await createPool('RESPONSABLE'),
};
oracledb.outFormat = oracledb.OUT_FORMAT_OBJECT;

export const textOut = { dir: oracledb.BIND_OUT, type: oracledb.STRING, maxSize: 128 };

// Les noms des procédures et paramètres sont définis par les routes du serveur.
// Toutes les valeurs reçues du client passent par les variables liées.
async function call(pool, procedure, params, returnsRows) {
  const binds = { ...params };
  if (returnsRows) binds.rowsOut = { dir: oracledb.BIND_OUT, type: oracledb.CURSOR };
  const placeholders = Object.keys(binds).map(key => ':' + key).join(', ');
  const connection = await pool.getConnection();
  try {
    const result = await connection.execute(
      `begin fablab_web.${procedure}(${placeholders}); end;`, binds);
    let output = result.outBinds;
    if (returnsRows) {
      const cursor = output.rowsOut;
      try {
        output = await cursor.getRows();
      } finally {
        await cursor.close();
      }
    }
    await connection.commit();
    return output;
  } catch (error) {
    await connection.rollback();
    throw error;
  } finally {
    await connection.close();
  }
}

export function auth(procedure, params, returnsRows = false) {
  return call(authPool, procedure, params, returnsRows);
}

export function list(req, procedure, params = {}) {
  return call(pools[req.session.user.role], procedure, { token: req.session.token, ...params }, true);
}

export function write(req, procedure, params) {
  return call(pools[req.session.user.role], procedure, { token: req.session.token, ...params }, false);
}
