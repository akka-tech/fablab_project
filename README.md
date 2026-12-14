# FABLAB · Les samedis du FABLAB

Application Oracle APEX 217655. Les pages de connexion et de contrôle des accès restent celles de l’application d’origine.

## Installation dans un schéma vide

Exécuter tables.sql une fois seulement, puis vues.sql, procedures_inscriptions.sql, fonctions.sql, trigger_journalisation.sql et apex/fablab_ui.sql dans cet ordre. Le dernier fichier nécessite APEX. Sous SQL Workshop, enlever les directives WHENEVER réservées au client SQL. Sur le schéma existant, conserver les données et contrôler les dépendances avant toute mise à jour.

## Création des groupes

Sur une nouvelle installation, le déclencheur TRG_ATELIER_GROUPES crée Groupe A, Groupe B et Groupe C dans la même transaction que l’atelier. Par défaut, les inscriptions sont ouvertes, chaque groupe a 12 places et la date est le premier samedi suivant la création. Le responsable peut ajuster les dates, les capacités et l’ouverture dans **Administration → Groupes et clôture des inscriptions**.

Le déclencheur s’applique aux nouveaux ateliers. Les ateliers déjà présents dans un schéma plus ancien conservent leurs données.

## Configuration des pages

- Accueil (page 1) affiche les inscriptions de l’étudiant connecté. Le processus FABLAB_RESPONSABLE_REDIRECT envoie les administrateurs vers la page 10000. FABLAB_ACTIONS gère les désistements personnels.
- Administration (page 10000) affiche les statistiques, les inscriptions, les ateliers, les groupes et les fiches étudiants. La page exige le rôle Administrator. La section **Inscriptions, liste d’attente et désistements** affiche le nom de l’étudiant, son atelier et son groupe, son statut et son rang le cas échéant. Le processus FABLAB_RESPONSABLE_ACTIONS appelle le gestionnaire des formulaires côté serveur.
- Ateliers, carte complète vers 3 avec P3_ID_ATELIER alimenté par la colonne ID_ATELIER une seule fois.
- Groupes, cartes sur V_CARTES_GROUPES avec la clause existante `ID_ATELIER = :P3_ID_ATELIER`. La colonne CAPACITE présente les places libres et le total. Conserver le lien vers P4_ID_GROUPE.
- Inscription, REG_INSCRIPTION en contenu dynamique, source `return fablab_ui.choix(:P4_ID_GROUPE);`. BTN_INSCRIRE déclenche PROCESS_INSCRIPTION. Le nom de connexion APEX doit correspondre à une seule adresse ETUDIANTS.EMAIL, sans distinction de casse. Le responsable peut choisir un étudiant. Le rôle Reader et la fiche étudiant sont deux éléments distincts. Vérifier l’identité avant de changer le courriel associé.

## Tests

Le bloc tests/smoke.sql génère ses propres données, vérifie la file, le retrait, la promotion et la journalisation puis revient au point de sauvegarde. Les séquences d’identité peuvent avancer. Le fichier historique tests/tests_fonctionnels.sql suppose un jeu de données différent, notamment le groupe 1011.

Le test tests/concurrency_xe.py cible uniquement une instance Oracle XE locale de développement. Il requiert SQL*Plus et une connexion locale SYSDBA, crée un schéma sans identifiant de connexion dans XEPDB1 puis le supprime. Il exécute les sources du dépôt dans ce schéma. Examiner les scripts avant toute exécution avec ces privilèges.

Résultat du 14 décembre 2026 sur Oracle XE, sessions 986 et 1109. Une place disponible. A obtient CONFIRMEE, B attend 4,99 secondes puis obtient EN_ATTENTE après le COMMIT de A. Le désistement entraîne la promotion et son écriture dans l’historique. Le schéma temporaire a été supprimé. Ce test ne modifie aucune donnée du workspace hébergé.

Le jeu de démonstration facultatif tests/demo_vide.sql est réservé à un schéma vide. Il installe trois ateliers de trois groupes, quatre étudiants fictifs et une file de deux personnes. Il ne crée aucun compte APEX.
