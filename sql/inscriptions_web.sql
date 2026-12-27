create or replace view v_inscriptions_web as
select i.id_inscription,i.id_etudiant,i.id_groupe,i.statut,a.id_atelier,a.titre,
       g.nom_groupe,e.prenom,e.nom,w.position,i.date_demande,
       pkg_fablab_inscriptions.peut_annuler(i.statut) peut_annuler,
       to_char(g.date_atelier,'YYYY-MM-DD') jour,
       to_char(i.date_demande,'DD/MM/YYYY HH24:MI') demande
from inscriptions i join groupes g on g.id_groupe=i.id_groupe
join ateliers a on a.id_atelier=g.id_atelier join etudiants e on e.id_etudiant=i.id_etudiant
left join v_attente w on w.id_inscription=i.id_inscription;
