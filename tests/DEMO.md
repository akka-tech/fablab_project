# Démonstration FABLAB · 14 décembre 2026

Le jeu [TEST] est déjà chargé dans l’application 217655. Les 12 fiches sont fictives et ne créent aucun compte APEX. Utiliser un compte responsable pour choisir un étudiant. Les groupes de démonstration sont distincts des groupes d’origine.

| Atelier | Groupe | Capacité | Confirmés | En attente | Annulés | État |
|---|---|---:|---:|---:|---:|---|
| Architecture et objets connectes | A | 2 | 2 | 2 | 1 | Complet |
| Architecture et objets connectes | B | 3 | 2 | 0 | 0 | Dernière place |
| Architecture et objets connectes | C | 4 | 1 | 0 | 0 | Fermé |
| Raspberry Pi et systemes embarques | A | 3 | 3 | 1 | 0 | Complet |
| Raspberry Pi et systemes embarques | B | 5 | 0 | 0 | 0 | Vide |
| Raspberry Pi et systemes embarques | C | 4 | 2 | 0 | 0 | Ouvert |

## Scénario à présenter

1. Dans Ateliers, ouvrir [TEST] Architecture, groupe B. Inscrire Naji [TEST] Nora. Sa demande prend la dernière place.
2. Inscrire Karimi [TEST] Adam dans ce même groupe. Il passe en attente au rang 1.
3. Dans Accueil, Espace responsable, ouvrir Inscriptions, liste d’attente et désistements. Se désister pour Nora dans ce groupe. Vérifier qu’Adam est confirmé et que Nora reste visible comme annulée.
4. Dans le groupe A, Amine attend devant Sara. Un désistement de Youssef doit promouvoir Amine et faire passer Sara au rang 1.

Ces actions modifient le jeu. Le groupe C permet de montrer le refus sans modifier les données.

## Résultats vérifiés

- SQL Workshop a exécuté le bloc de préparation et ses assertions sans erreur. Les essais supplémentaires ont été annulés par retour au point de sauvegarde. Les 14 demandes initiales et leurs 16 événements restent disponibles.
- L’interface APEX a affiché les 14 statuts et les trois rangs attendus. Le groupe fermé a refusé Nora (ORA-20002). Le groupe A a refusé le doublon d’Imane (ORA-20003).
- Sur Oracle XE local, les sessions 1227 et 12 ont demandé la dernière place du groupe B. La seconde a attendu 5 secondes avant de recevoir EN_ATTENTE. Après retrait de Nora, Adam a été promu et la promotion a été journalisée.

## Réutilisation

Dans un autre schéma FABLAB déjà installé, exécuter FABLAB_demo_217655.sql une seule fois. Les dates sont calculées pour les deux samedis des semaines suivantes. Ne pas cumuler les jeux de démonstration si l’on souhaite retrouver uniquement les totaux de ce tableau.

retirer_demo_217655.sql est facultatif. Il supprime les fiches [TEST] du jeu et leurs inscriptions et historiques, y compris les essais ultérieurs entre ces fiches. Il refuse les liens avec des enregistrements externes. Sauvegarder les résultats éventuels avant ce nettoyage. Le script demo_xe.py est destiné uniquement à Oracle XE local et nécessite SQL*Plus et SYSDBA. Il crée puis supprime un schéma temporaire sans connexion.
