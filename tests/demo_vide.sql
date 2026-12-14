-- Démonstration facultative dans un schéma vide seulement.
declare
  a number;
  g number;
  s varchar2(20);
  n number;
  type ids is table of number index by pls_integer;
  students ids;
  titles sys.odcivarchar2list:=sys.odcivarchar2list('Initiation à Arduino','Impression 3D','Robotique');
begin
  savepoint avant_demo;
  select (select count(*) from ateliers)+(select count(*) from etudiants) into n from dual;
  if n<>0 then raise_application_error(-20980,'Démonstration réservée à un schéma vide.'); end if;
  for i in 1..4 loop
    insert into etudiants(nom,prenom,email,filiere)
    values('Démo','Étudiant '||i,'student'||i||'@example.invalid','Informatique')
    returning id_etudiant into n;
    students(i):=n;
  end loop;
  for i in 1..3 loop
    insert into ateliers(titre) values(titles(i)) returning id_atelier into a;
    for j in 1..3 loop
      update groupes
         set date_atelier=trunc(sysdate,'IW')+5+7*i,
             capacite=case when j=1 then 1 else 12 end,
             statut=case when j=3 then 'FERME' else 'OUVERT' end
       where id_atelier=a and nom_groupe='Groupe '||chr(64+j)
      returning id_groupe into g;
      if i=1 and j=1 then
        for k in 1..3 loop inscrire_etudiant(students(k),g,s); end loop;
      end if;
    end loop;
  end loop;
  commit;
exception when others then rollback to avant_demo; raise;
end;
/
