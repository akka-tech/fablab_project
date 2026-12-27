# Démonstration FABLAB

La commande `npm run db:local` installe le jeu [TEST] dans Oracle XE lors de la première installation. Le tableau décrit son état initial. Les identifiants de démonstration figurent dans le [README](../README.md).

| Atelier | Groupe | Capacité | Confirmés | En attente | Annulés | État |
|---|---|---:|---:|---:|---:|---|
| Architecture et objets connectes | A | 2 | 2 | 2 | 1 | Complet |
| Architecture et objets connectes | B | 3 | 2 | 0 | 0 | Dernière place |
| Architecture et objets connectes | C | 4 | 1 | 0 | 0 | Fermé |
| Raspberry Pi et systemes embarques | A | 3 | 3 | 1 | 0 | Complet |
| Raspberry Pi et systemes embarques | B | 5 | 0 | 0 | 0 | Vide |
| Raspberry Pi et systemes embarques | C | 4 | 2 | 0 | 0 | Ouvert |

## Scénario à présenter

1. Avec le compte de Nora (`fab217655.11@example.invalid`), ouvrir le groupe B de l’atelier [TEST] Architecture et objets connectes. S’inscrire pour prendre la dernière place.
2. Se déconnecter puis se connecter avec le compte d’Adam (`fab217655.12@example.invalid`). S’inscrire au même groupe et vérifier le rang 1 en liste d’attente.
3. Revenir au compte de Nora et annuler sa demande dans **Mes inscriptions**.
4. Avec le compte responsable, consulter les inscriptions du groupe B. Vérifier qu’Adam est confirmé et que la demande de Nora est conservée avec le statut annulé.

Ce scénario modifie les données. Pour tester la promotion sans modifier la base de l’application, lancer `python tests/demo_xe.py` depuis la racine du projet.

Dans un autre schéma FABLAB déjà installé, exécuter FABLAB_demo_217655.sql une seule fois. Les dates sont calculées pour les deux samedis des semaines suivantes. Ne pas cumuler les jeux de démonstration si l’on souhaite retrouver uniquement les totaux de ce tableau.

retirer_demo_217655.sql est facultatif. Il supprime les fiches [TEST] du jeu et leurs inscriptions et historiques, y compris les essais ultérieurs entre ces fiches. Il refuse les liens avec des enregistrements externes. Sauvegarder les résultats éventuels avant ce nettoyage. Le script demo_xe.py est destiné uniquement à Oracle XE local et nécessite SQL*Plus et SYSDBA. Il crée puis supprime un schéma temporaire sans connexion.
