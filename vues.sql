create or replace view v_attente as
select id_inscription,id_groupe,date_demande,
 row_number() over(partition by id_groupe order by date_demande,id_inscription) position
from inscriptions where statut='ATTENTE';

create or replace view v_groupes as
select g.id_groupe,g.id_atelier,g.nom_groupe,g.date_atelier,g.capacite,g.statut,
       nvl(b.confirmes,0) confirmes,
       greatest(g.capacite-nvl(b.confirmes,0),0) places_disponibles,
       round(100*nvl(b.confirmes,0)/g.capacite) taux,
       nvl(b.attente,0) attente, nvl(b.demandes,0) demandes,
       sum(nvl(b.demandes,0)) over (partition by g.id_atelier) demandes_atelier
from groupes g left join (
    select id_groupe, count(*) demandes,
           count(case when statut='CONFIRMEE' then 1 end) confirmes,
           count(case when statut='ATTENTE' then 1 end) attente
      from inscriptions group by id_groupe
) b on b.id_groupe=g.id_groupe;
