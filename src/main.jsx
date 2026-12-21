import React, { useEffect, useState } from 'react';
import { createRoot } from 'react-dom/client';
import './style.css';

const labels = { CONFIRMEE: 'Confirmée', ATTENTE: 'En attente', ANNULEE: 'Annulée', OUVERT: 'Ouvert', FERME: 'Fermé' };
const dateLabel = day => new Intl.DateTimeFormat('fr-MA', { dateStyle: 'long', timeZone: 'UTC' }).format(new Date(day + 'T00:00:00Z'));
const byStatus = row => labels[row.STATUT] ?? row.STATUT;
const workshopPageSize = 5;

async function api(path, method = 'GET', data = {}) {
  const options = method === 'GET' ? {} : { method, headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) };
  const response = await fetch('/api' + path, options);
  if (!response.ok) {
    const payload = await response.json().catch(() => ({}));
    throw new Error(payload.error ?? 'Connexion serveur indisponible.');
  }
  if (response.status === 204) return null;
  const contentType = response.headers.get('content-type') ?? '';
  if (response.status === 201 && !contentType.startsWith('application/json')) return null;
  return response.json();
}

function useRows(path, version) {
  const [state, setState] = useState({ rows: [], loading: true, error: '' });
  useEffect(() => {
    let active = true;
    if (!path) return;
    setState({ rows: [], loading: true, error: '' });
    api(path).then(rows => {
      if (active) setState({ rows, loading: false, error: '' });
    }).catch(error => {
      if (active) setState({ rows: [], loading: false, error: error.message });
    });
    return () => { active = false; };
  }, [path, version]);
  return state;
}

function Message({ text, error }) {
  return text && <p role={error ? 'alert' : 'status'} className={'message ' + (error ? 'error' : '')}>{text}</p>;
}

function Loading({ result, empty = 'Aucun résultat.', children }) {
  if (result.loading) return <p role="status" className="empty">Chargement…</p>;
  if (result.error) return <Message text={result.error} error />;
  if (!result.rows.length) return <p className="empty">{empty}</p>;
  return children(result.rows);
}

function Brand() {
  return <div className="brand"><span className="brand-mark" aria-hidden="true">▦</span><span>FABLAB</span></div>;
}

function Login({ onLogin }) {
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  async function submit(event) {
    event.preventDefault();
    const values = Object.fromEntries(new FormData(event.currentTarget));
    setBusy(true);
    setError('');
    try { onLogin((await api('/login', 'POST', values)).user); }
    catch (failure) { setError(failure.message); }
    finally { setBusy(false); }
  }
  return <main className="login-shell">
    <section className="login-visual blueprint">
      <Brand />
      <div><div className="eyebrow">CAMPUS / ATELIERS PRATIQUES</div>
        <h1>Les samedis<br />du FABLAB<span>.</span></h1>
        <p>Découvrez le programme et choisissez votre groupe.</p>
      </div>
      <div className="visual-foot"><span>ATELIERS DU SAMEDI</span><span>◫</span></div>
    </section>
    <form className="login-form" onSubmit={submit}>
      <h2>Connexion</h2>
      <label>Adresse e-mail<input name="email" type="email" autoComplete="username" required /></label>
      <label>Mot de passe<input name="password" type="password" autoComplete="current-password" required /></label>
      <Message text={error} error />
      <button className="primary" disabled={busy}>{busy ? 'Connexion…' : 'Se connecter'} <span aria-hidden="true">→</span></button>
    </form>
  </main>;
}

function Badge({ status }) {
  return <span className={'badge ' + status.toLowerCase()}>{labels[status]}</span>;
}

function SeatBar({ group }) {
  const used = group.CAPACITE - group.PLACES_DISPONIBLES;
  return <div className="seatbar">
    <span>{group.PLACES_DISPONIBLES} place{group.PLACES_DISPONIBLES !== 1 ? 's' : ''} libre{group.PLACES_DISPONIBLES !== 1 ? 's' : ''} sur {group.CAPACITE}</span>
    <progress aria-label="Places occupées" value={used} max={group.CAPACITE} />
  </div>;
}

function Catalog({ version, bookings, mutate, busy }) {
  const workshops = useRows('/ateliers', version);
  const [selected, setSelected] = useState(null);
  const groups = useRows(selected ? '/ateliers/' + selected.ID_ATELIER + '/groupes' : null, version);
  const activeBooking = bookings.find(row => row.ID_ATELIER === selected?.ID_ATELIER &&
    (row.STATUT === 'CONFIRMEE' || row.STATUT === 'ATTENTE'));
  if (selected) return <section>
    <button className="back" onClick={() => setSelected(null)}>← Tous les ateliers</button>
    <div className="section-head"><div><div className="eyebrow">CHOISIR UN GROUPE</div><h2>{selected.TITRE}</h2></div></div>
    <Loading result={groups} empty="Aucun groupe pour cet atelier.">{rows => <div className="groups">{rows.map(group => {
      const existing = bookings.find(row => row.ID_GROUPE === group.ID_GROUPE);
      return <article className="group-card" key={group.ID_GROUPE}>
        <div className="group-head"><div><h3>{group.NOM_GROUPE}</h3><p>{dateLabel(group.JOUR)}</p></div><Badge status={group.STATUT} /></div>
        <SeatBar group={group} />
        {existing ? <Badge status={existing.STATUT} /> : activeBooking ?
          <p>Vous avez une inscription active dans {activeBooking.NOM_GROUPE}. Pour changer de groupe, désistez-vous dans Mes inscriptions.</p> :
          <button className="primary" disabled={busy || group.STATUT === 'FERME'} onClick={() => mutate(async () => {
            const { status } = await api('/inscriptions', 'POST', { groupId: group.ID_GROUPE });
            return status === 'CONFIRMEE' ? 'Votre inscription est confirmée.' : 'Votre demande a été ajoutée à la liste d’attente.';
          })}>{group.STATUT === 'FERME' ? 'Inscriptions closes' : group.PLACES_DISPONIBLES ? 'S’inscrire' : 'Rejoindre la liste d’attente'}</button>}
      </article>;
    })}</div>}</Loading>
  </section>;
  return <section>
    <div className="hero blueprint"><div><div className="eyebrow">PROGRAMME</div><h2>Ateliers du samedi</h2><p>Choisissez un atelier pour consulter ses groupes et les places libres.</p></div><div className="workbench" aria-hidden="true"><span>A</span><span>B</span><span>C</span></div></div>
    <Loading result={workshops} empty="Aucun atelier programmé.">{rows => <div className="catalog">{rows.map(workshop =>
      <button className="workshop" key={workshop.ID_ATELIER} onClick={() => setSelected(workshop)}>
        <span className="workshop-symbol" aria-hidden="true">▦</span><strong>{workshop.TITRE}</strong><span>Voir les groupes <b aria-hidden="true">↗</b></span>
      </button>
    )}</div>}</Loading>
  </section>;
}

function Registrations({ result, admin = false, version, mutate, busy }) {
  const [status, setStatus] = useState('');
  const [search, setSearch] = useState('');
  const [workshopId, setWorkshopId] = useState('');
  const [groupId, setGroupId] = useState('');
  const catalog = useRows(admin ? '/admin/groupes' : null, version);
  const workshops = new Map(catalog.rows.map(row => [row.ID_ATELIER, row.TITRE]));
  const groups = catalog.rows.filter(row => String(row.ID_ATELIER) === workshopId);
  const searchTerm = search.trim().toLowerCase();
  const rows = result.rows.filter(row =>
    (!workshopId || String(row.ID_ATELIER) === workshopId) &&
    (!groupId || String(row.ID_GROUPE) === groupId) &&
    (!status || row.STATUT === status) &&
    (!searchTerm || (row.PRENOM + ' ' + row.NOM + ' ' + row.TITRE).toLowerCase().includes(searchTerm))
  );
  return <section>
    <div className="section-head"><div><div className="eyebrow">{admin ? 'SUIVI' : 'ESPACE ÉTUDIANT'}</div><h2>{admin ? 'Inscriptions' : 'Mes inscriptions'}</h2></div></div>
    <div className="filters">
      {admin && <>
        <label>Rechercher<input type="search" placeholder="Étudiant ou atelier" value={search} onChange={event => setSearch(event.target.value)} /></label>
        <label>Atelier
          <select value={workshopId} disabled={catalog.loading || !!catalog.error || !workshops.size} onChange={event => {
            setWorkshopId(event.target.value);
            setGroupId('');
          }}>
            <option value="">Tous les ateliers</option>
            {[...workshops].map(([id, title]) => <option key={id} value={id}>{title}</option>)}
          </select>
        </label>
        <label>Groupe
          <select value={groupId} disabled={!workshopId || !groups.length} onChange={event => setGroupId(event.target.value)}>
            <option value="">{workshopId ? 'Tous les groupes' : 'Choisir un atelier'}</option>
            {groups.map(group => <option key={group.ID_GROUPE} value={group.ID_GROUPE}>{group.NOM_GROUPE}</option>)}
          </select>
        </label>
      </>}
      <label>Statut<select value={status} onChange={event => setStatus(event.target.value)}><option value="">Tous les statuts</option>{['CONFIRMEE','ATTENTE','ANNULEE'].map(value => <option key={value} value={value}>{labels[value]}</option>)}</select></label>
    </div>
    <Message text={catalog.error && "Impossible de charger les filtres Atelier et Groupe."} error />
    <Loading result={{ ...result, rows }} empty="Aucune inscription correspondante.">{filtered => <div className="table-scroll registrations"><table><thead><tr>{admin && <th>Étudiant</th>}<th>Atelier / Groupe</th><th>Statut</th><th>Demande</th>{!admin && <th>Action</th>}</tr></thead><tbody>
      {filtered.map(row => <tr key={row.ID_INSCRIPTION}>{admin && <td data-label="Étudiant">{row.PRENOM} {row.NOM}</td>}<td data-label="Atelier / Groupe"><strong>{row.TITRE}</strong><small>{row.NOM_GROUPE} · {dateLabel(row.JOUR)}</small></td>
        <td data-label="Statut"><Badge status={row.STATUT} />{row.POSITION && <small>Rang {row.POSITION}</small>}</td><td data-label="Demande">{row.DEMANDE}</td>
        {!admin && <td>{row.STATUT !== 'ANNULEE' && <button className="secondary" disabled={busy} onClick={() => {
          if (window.confirm('Annuler cette inscription ?')) mutate(async () => {
            await api('/inscriptions/' + row.ID_INSCRIPTION + '/annuler', 'POST');
            return 'Votre inscription a été annulée.';
          });
        }}>Se désister</button>}</td>}
      </tr>)}
    </tbody></table></div>}</Loading>
  </section>;
}

function submitForm(event, mutate, action) {
  event.preventDefault();
  const form = event.currentTarget;
  const values = Object.fromEntries(new FormData(form));
  mutate(() => action(values, form));
}

function Admin({ page, version, busy, mutate }) {
  const path = { dashboard: '/admin/groupes', ateliers: '/ateliers', groupes: '/admin/groupes', etudiants: '/admin/etudiants', inscriptions: '/admin/inscriptions' }[page];
  const result = useRows(path, version);
  const [workshopPage, setWorkshopPage] = useState(1);
  const workshopPages = Math.max(1, Math.ceil(result.rows.length / workshopPageSize));
  const currentWorkshopPage = Math.min(workshopPage, workshopPages);
  const firstWorkshop = (currentWorkshopPage - 1) * workshopPageSize;
  useEffect(() => {
    if (page === 'ateliers' && !result.loading && !result.error && workshopPage > workshopPages) {
      setWorkshopPage(workshopPages);
    }
  }, [page, result.loading, result.error, workshopPage, workshopPages]);
  if (page === 'inscriptions') return <Registrations result={result} admin version={version} />;
  const titles = { dashboard: 'Tableau de bord', ateliers: 'Ateliers', groupes: 'Groupes', etudiants: 'Étudiants' };
  return <section>
    <div className="section-head"><div><div className="eyebrow">ESPACE RESPONSABLE</div><h2>{titles[page]}</h2></div></div>
    {page === 'ateliers' && <form className="edit-line" onSubmit={event => submitForm(event, mutate, async (values, form) => {
      await api('/admin/ateliers', 'POST', values); form.reset(); return 'Atelier créé avec ses groupes A, B et C.';
    })}><label>Nouvel atelier<input name="title" maxLength={200} required /></label><button className="primary" disabled={busy}>Créer l’atelier</button></form>}
    {page === 'etudiants' && <form className="edit-line students-form" onSubmit={event => submitForm(event, mutate, async (values, form) => {
      await api('/admin/etudiants', 'POST', values); form.reset(); return 'Fiche étudiant et compte créés.';
    })}>
      <label>Prénom<input name="firstName" maxLength={80} required /></label><label>Nom<input name="name" maxLength={80} required /></label>
      <label>E-mail<input name="email" type="email" maxLength={254} required /></label><label>Filière<input name="programme" maxLength={100} required /></label>
      <label>Mot de passe<input name="password" type="password" minLength={10} maxLength={128} autoComplete="new-password" required /></label>
      <button className="primary" disabled={busy}>Ajouter l’étudiant</button>
    </form>}
    <Loading result={result}>{rows => {
      if (page === 'ateliers') return <>
        <div className="admin-list">{rows.slice(firstWorkshop, firstWorkshop + workshopPageSize).map(row => <form className="edit-line" key={row.ID_ATELIER} onSubmit={event => submitForm(event, mutate, async values => {
        await api('/admin/ateliers/' + row.ID_ATELIER, 'PATCH', values); return 'Atelier mis à jour.';
      })}><label>Titre<input name="title" defaultValue={row.TITRE} maxLength={200} required /></label>
        <button className="secondary" disabled={busy}>Enregistrer</button><button type="button" className="danger" disabled={busy} onClick={() => {
          if (window.confirm('Supprimer cet atelier et ses groupes sans inscription ?')) mutate(async () => {
            await api('/admin/ateliers/' + row.ID_ATELIER, 'DELETE'); return 'Atelier supprimé.';
          });
        }}>Supprimer</button></form>)}</div>
        {workshopPages > 1 && <div className="workshop-pagination" role="group" aria-label="Pagination des ateliers">
          <button type="button" className="secondary" disabled={busy || currentWorkshopPage === 1} onClick={() => setWorkshopPage(currentWorkshopPage - 1)}>Précédent</button>
          <p role="status">Page {currentWorkshopPage} sur {workshopPages}</p>
          <button type="button" className="secondary" disabled={busy || currentWorkshopPage === workshopPages} onClick={() => setWorkshopPage(currentWorkshopPage + 1)}>Suivant</button>
        </div>}
      </>;
      if (page === 'groupes') return <div className="admin-list">{rows.map(row => <form className="edit-line" key={row.ID_GROUPE} onSubmit={event => submitForm(event, mutate, async values => {
        await api('/admin/groupes/' + row.ID_GROUPE, 'PATCH', values); return 'Groupe mis à jour.';
      })}><div className="form-title"><strong>{row.TITRE}</strong><small>{row.NOM_GROUPE}</small></div>
        <label>Samedi<input name="day" type="date" defaultValue={row.JOUR} required /></label>
        <label>Capacité<input name="capacity" type="number" min="1" max="999999" defaultValue={row.CAPACITE} required /></label>
        <label>Inscriptions<select name="status" defaultValue={row.STATUT}><option value="OUVERT">Ouvertes</option><option value="FERME">Closes</option></select></label>
        <button className="secondary" disabled={busy}>Enregistrer</button></form>)}</div>;
      if (page === 'etudiants') return <div className="admin-list">{rows.map(row => <form className="edit-line" key={row.ID_ETUDIANT} onSubmit={event => submitForm(event, mutate, async values => {
        await api('/admin/etudiants/' + row.ID_ETUDIANT, 'PATCH', values); return 'Fiche étudiante mise à jour.';
      })}><div className="form-title"><strong>{row.EMAIL}</strong></div>
        <label>Prénom<input name="firstName" defaultValue={row.PRENOM} maxLength={80} required /></label>
        <label>Nom<input name="name" defaultValue={row.NOM} maxLength={80} required /></label>
        <label>Filière<input name="programme" defaultValue={row.FILIERE} maxLength={100} required /></label>
        <button className="secondary" disabled={busy}>Enregistrer</button></form>)}</div>;
      const stats = new Map();
      for (const row of rows) {
        if (!stats.has(row.ID_ATELIER)) stats.set(row.ID_ATELIER, { name: row.TITRE, groups: [], requests: 0 });
        const workshop = stats.get(row.ID_ATELIER);
        workshop.groups.push(row);
        workshop.requests += row.DEMANDES;
      }
      return <div className="dashboard">{[...stats.values()].sort((a, b) => b.requests - a.requests).map(workshop => <article className="panel" key={workshop.groups[0].ID_ATELIER}>
        <h3>{workshop.name}</h3><p className="demand">{workshop.requests} demande{workshop.requests !== 1 ? 's' : ''}, annulations comprises</p>{workshop.groups.map(row => <div key={row.ID_GROUPE} className="stat-row"><strong>{row.NOM_GROUPE}</strong><Badge status={row.STATUT} /><SeatBar group={row} /><span>{Math.round(100 * (row.CAPACITE - row.PLACES_DISPONIBLES) / row.CAPACITE)} %</span><span>{row.ATTENTE} en attente</span></div>)}
      </article>)}</div>;
    }}</Loading>
  </section>;
}

function Workspace({ user, signOut }) {
  const manager = user.role === 'RESPONSABLE';
  const nav = manager ? [['dashboard','Tableau de bord'],['inscriptions','Inscriptions'],['ateliers','Ateliers'],['groupes','Groupes'],['etudiants','Étudiants']]
    : [['catalog','Ateliers'],['mes-inscriptions','Mes inscriptions']];
  const [page, setPage] = useState(nav[0][0]);
  const [version, refresh] = useState(0);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState({});
  const bookings = useRows(manager ? null : '/inscriptions', version);
  async function mutate(action) {
    setBusy(true); setMessage({});
    try { setMessage({ text: await action() }); refresh(value => value + 1); }
    catch (error) { setMessage({ text: error.message, error: true }); }
    finally { setBusy(false); }
  }
  async function logout() {
    try { await api('/logout', 'POST'); signOut(); } catch (error) { setMessage({ text: error.message, error: true }); }
  }
  return <>
    <header className="top"><div className="top-inner"><Brand /><div className="account"><span>{user.name}</span><button className="quiet" onClick={logout}>Déconnexion</button></div></div></header>
    <div className="workspace">
      <nav aria-label={manager ? 'Espace responsable' : 'Espace étudiant'}>
        <p className="eyebrow">{manager ? 'RESPONSABLE' : 'ÉTUDIANT'}</p>
        {nav.map(([value, label]) => <button key={value} aria-current={page === value ? 'page' : undefined} onClick={() => {
          setPage(value);
          setMessage({});
          if (!manager) refresh(version => version + 1);
        }}>{label}</button>)}
      </nav>
      <main className="content">
        <Message {...message} />
        {manager ? <Admin key={page} page={page} version={version} busy={busy} mutate={mutate} />
          : page === 'catalog' ? <Catalog version={version} bookings={bookings.rows} busy={busy} mutate={mutate} />
          : <Registrations result={bookings} mutate={mutate} busy={busy} />}
      </main>
    </div>
  </>;
}

function App() {
  const [user, setUser] = useState(undefined);
  const [error, setError] = useState('');
  useEffect(() => { api('/session').then(value => setUser(value.user)).catch(failure => setError(failure.message)); }, []);
  if (error) return <main className="startup"><Brand /><Message text={error} error /><button onClick={() => window.location.reload()}>Réessayer</button></main>;
  if (user === undefined) return <main className="startup"><Brand /><p role="status">Chargement…</p></main>;
  return user ? <Workspace user={user} signOut={() => setUser(null)} /> : <Login onLogin={setUser} />;
}
createRoot(document.getElementById('root')).render(<App />);
