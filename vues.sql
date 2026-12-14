create or replace view v_groupes as
select g.id_groupe,g.id_atelier,g.nom_groupe,g.date_atelier,g.capacite,g.statut,
 greatest(g.capacite-(select count(*) from inscriptions i where i.id_groupe=g.id_groupe and i.statut='CONFIRMEE'),0) places_disponibles
from groupes g;

create or replace view v_attente as
select id_inscription,id_groupe,date_demande,
 row_number() over(partition by id_groupe order by date_demande,id_inscription) position
from inscriptions where statut='ATTENTE';
