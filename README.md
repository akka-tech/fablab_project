# FABLAB · Les samedis du FABLAB

React et Vite pour l’interface, Express pour l’API, Oracle pour les données. Le serveur appelle le package PL/SQL existant pour les inscriptions et les désistements. Le déclencheur de création d’un atelier provisionne ses groupes A, B et C avec 12 places chacun.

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
- Oracle. Le package PKG_FABLAB_INSCRIPTIONS conserve le contrôle des doublons, le verrou du groupe et la promotion dans l’ordre d’arrivée. Express valide les rôles et valide la transaction en cas de succès. Le déclencheur de journalisation conserve les transitions dans HISTORIQUE_INSCRIPTIONS.
- Authentification. Le script server/auth.sql crée la table COMPTES. L’API récupère l’identité à partir de la session. Les mots de passe sont hachés avec scrypt et un sel par compte.

## Vérification

Le test `python tests/demo_xe.py` utilise SQL*Plus et un schéma Oracle XE temporaire. Il vérifie les groupes automatiques et la concurrence sur la dernière place. Le test SQL `tests/smoke.sql` utilise une transaction annulée. Les scripts APEX historiques restent dans le dépôt.

## Mise à jour d’une installation existante

Depuis le dossier du projet, ouvrir SQL*Plus avec `sqlplus FABLAB_WEB@localhost:1521/XEPDB1` et saisir le mot de passe `DB_PASSWORD` de votre fichier `.env` lorsqu’il est demandé. Exécuter `@procedures_inscriptions.sql`, puis quitter SQL*Plus. Relancer `npm run build` et redémarrer le serveur Express. Les inscriptions actives déjà présentes sont conservées.

## Installation manuelle dans un schéma Oracle vide

Exécuter tables.sql, vues.sql, procedures_inscriptions.sql, fonctions.sql, trigger_journalisation.sql et server/auth.sql dans cet ordre. Le jeu fictif facultatif se trouve dans tests/FABLAB_demo_217655.sql. Le script scripts/setup-local.js montre comment générer les comptes et leurs hachages pour les démonstrations. Renseigner .env à partir de .env.example.
