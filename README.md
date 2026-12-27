# FABLAB · Les samedis du FABLAB

React et Vite pour l’interface, Express pour l’API, Oracle pour les données. Le serveur appelle le package PL/SQL existant pour les inscriptions et les désistements. Le déclencheur de création d’un atelier provisionne ses groupes A, B et C avec 12 places chacun.

## Aperçu de l’application

Captures réalisées avec des données de démonstration.

**Espace étudiant**

![Choix d’un groupe et places disponibles](docs/screenshots/03-etudiant-groupes.png)

[Connexion](docs/screenshots/01-connexion.png) · [Catalogue des ateliers](docs/screenshots/02-etudiant-ateliers.png) · [Mes inscriptions](docs/screenshots/04-etudiant-inscriptions.png)

**Espace responsable**

![Tableau de bord avec les places disponibles et les listes d’attente](docs/screenshots/05-responsable-tableau-de-bord.png)

[Liste d’attente](docs/screenshots/06-responsable-liste-attente.png) · [Gestion des ateliers](docs/screenshots/07-responsable-ateliers.png) · [Gestion des groupes](docs/screenshots/08-responsable-groupes.png) · [Gestion des étudiants](docs/screenshots/09-responsable-etudiants.png)

## Démarrer en local

Sur Windows, utiliser Node.js 22.12+ et Oracle XE avec SQL*Plus, XEPDB1 et le listener Oracle actifs. Le script d’installation utilise l’authentification locale SYSDBA pour créer le schéma FABLAB_WEB, charger les objets SQL et peupler les données fictives. Il écrit les paramètres dans le fichier ignoré .env.

```sh
npm ci
npm run db:local
npm run build
npm start
```

Ouvrir http://127.0.0.1:3000. Pour modifier l’interface, arrêter le serveur et lancer `npm run dev`, puis ouvrir l’adresse indiquée par Vite. Sur une installation déjà configurée, reprendre à la commande de démarrage sans réexécuter db:local.

| Rôle de démonstration | Identifiant |
|---|---|
| Responsable | responsable@fablab.test |
| Étudiante avec une inscription confirmée | fab217655.3@example.invalid |
| Étudiante pour tester une nouvelle inscription | fab217655.11@example.invalid |
| Étudiant pour tester la liste d’attente | fab217655.12@example.invalid |

Le mot de passe partagé de ces comptes fictifs est `FablabDemo!2026`. Ils sont réservés à l’installation locale. Le serveur écoute sur l’interface locale et conserve les sessions en mémoire, lesquelles sont perdues au redémarrage.

## Fonctionnement

- Étudiant. Consulter les ateliers, voir les disponibilités, s’inscrire, consulter ses statuts et son rang, se désister.
- Une seule inscription active (confirmée ou en attente) est autorisée par atelier. Après un désistement, l’étudiant peut choisir un autre groupe du même atelier. L’historique de chaque demande est conservé.
- Responsable. Consulter le taux de remplissage et les ateliers les plus demandés, rechercher les demandes et les filtrer par atelier, groupe et statut, gérer les ateliers et étudiants et modifier les groupes, y compris l’ouverture des inscriptions.
- Oracle. Le package PKG_FABLAB_INSCRIPTIONS conserve le contrôle des doublons, le verrou du groupe et la promotion dans l’ordre d’arrivée. Oracle contrôle les rôles. Le pilote valide la transaction après succès. Le déclencheur de journalisation conserve les transitions dans HISTORIQUE_INSCRIPTIONS.
- Authentification. Le script [sql/comptes.sql](sql/comptes.sql) crée la table COMPTES. L’API récupère l’identité à partir de la session. Les mots de passe sont hachés avec scrypt et un sel par compte.

## Vérification

Le test `python tests/demo_xe.py` utilise SQL*Plus et un schéma Oracle XE temporaire. Il vérifie les groupes automatiques et la concurrence sur la dernière place. Le test SQL `tests/smoke.sql` utilise une transaction annulée. Les scripts APEX historiques restent dans le dépôt.

## Mise à jour d’une installation existante

Arrêter Express, puis lancer ces commandes à la racine du projet avec le compte Windows qui peut ouvrir SQL*Plus en SYSDBA. Le script utilise XEPDB1 et conserve les données du schéma FABLAB_WEB.

```sh
npm run db:access
npm run build
npm start
```

La première installation avec `npm run db:local` inclut cette étape. Le script génère les mots de passe des trois comptes techniques dans le fichier local `.env`. Conserver ce fichier pour les mises à jour.

## Droits d’accès Oracle

FABLAB_WEB possède les tables et les procédures. Express utilise trois comptes techniques.

| Compte | Rôle et droits |
|---|---|
| FABLAB_AUTH | Exécution de SEL_CONNEXION, OUVRIR_SESSION, SESSION_WEB et FERMER_SESSION |
| FABLAB_ETUDIANT | FABLAB_R_ETUDIANT donne accès au catalogue et au package ESPACE_ETUDIANT pour les demandes personnelles |
| FABLAB_RESPONSABLE | FABLAB_R_RESPONSABLE donne accès au catalogue et au package ESPACE_RESPONSABLE pour la gestion et les statistiques |

Les scripts de [sql/](sql/) sont organisés par responsabilité.

- [roles.sql](sql/roles.sql) crée les rôles. [privileges.sql](sql/privileges.sql) attribue les droits d’exécution.
- [authentification.sql](sql/authentification.sql) compare l’empreinte du mot de passe et gère les sessions Oracle. Node calcule l’empreinte scrypt avec le sel du compte et gère le cookie HTTP.
- [autorisation.sql](sql/autorisation.sql) vérifie la validité du jeton et le rôle en base, puis retrouve l’identité de l’étudiant.
- [validation.sql](sql/validation.sql) valide les champs et normalise les adresses électroniques.
- [catalogue.sql](sql/catalogue.sql) fournit les ateliers et les groupes.
- [etudiant.sql](sql/etudiant.sql) et [responsable.sql](sql/responsable.sql) exposent les opérations de chaque espace.
- [procedures_inscriptions.sql](procedures_inscriptions.sql) contient les règles communes aux inscriptions.

Les routes [Express](server/index.js) passent les paramètres au [pilote Oracle](server/oracle.js). Les comptes techniques utilisent des procédures avec paramètres liés et curseurs de sortie.

Pour vérifier les droits avec les comptes de démonstration, lancer `node --env-file=.env tests/access.js` après compilation. Le test utilise le port 3098 et crée puis supprime un atelier temporaire.

## Règles de gestion dans Oracle

- RG01–RG02. Le déclencheur `TRG_ATELIER_GROUPES` crée les groupes A, B et C. La table impose une capacité positive et `modifier_groupe` contrôle les changements.
- RG03–RG06 et RG11. `inscrire_etudiant` verrouille l’étudiant puis le groupe, vérifie les doublons et détermine le statut à partir des places calculées par `V_GROUPES`.
- RG07–RG08. `promouvoir` parcourt `V_ATTENTE` par rang (date puis identifiant). Une augmentation de capacité et un désistement utilisent cette même procédure.
- RG09–RG10. `annuler_inscription` conserve la demande annulée et le déclencheur `TRG_HISTORIQUE` journalise la transition. Les clés étrangères protègent cet historique lors de la suppression d’un atelier.
- RG12. Les procédures utilisent des verrous et des points de sauvegarde. L’appelant valide la transaction entière après succès, ou l’annule en cas d’erreur.

## Installation manuelle dans un schéma Oracle vide

Dans le schéma local FABLAB_WEB, exécuter tables.sql, vues.sql, procedures_inscriptions.sql, fonctions.sql, trigger_journalisation.sql et [sql/comptes.sql](sql/comptes.sql) dans cet ordre. Le jeu fictif facultatif se trouve dans tests/FABLAB_demo_217655.sql. Le script scripts/setup-local.js montre comment générer les comptes et leurs hachages pour les démonstrations. Renseigner .env à partir de .env.example puis lancer `npm run db:access`.
