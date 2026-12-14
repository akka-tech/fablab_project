-- Nettoyage facultatif du jeu fictif uniquement. Refuse les liens avec des donnees externes.
declare
 b constant number:=21765500;
 n number;
begin
 savepoint avant_nettoyage;
 select count(*) into n from etudiants where id_etudiant between b+1 and b+12 and email='fab217655.'||(id_etudiant-b)||'@example.invalid' and nom like '% [TEST]';
 if n<>12 then raise_application_error(-20980,'Etudiants de test absents ou modifies.'); end if;
 select count(*) into n from ateliers where (id_atelier=b+1 and titre='[TEST] Architecture et objets connectes') or (id_atelier=b+2 and titre='[TEST] Raspberry Pi et systemes embarques');
 if n<>2 then raise_application_error(-20981,'Ateliers de test absents ou modifies.'); end if;
 select count(*) into n from groupes where id_groupe between b+1 and b+6 and id_atelier=b+ceil((id_groupe-b)/3) and nom_groupe='Groupe '||chr(65+mod(id_groupe-b-1,3));
 if n<>6 then raise_application_error(-20982,'Groupes absents ou modifies.'); end if;
 select count(*) into n from inscriptions where
 (id_groupe between b+1 and b+6 and id_etudiant not between b+1 and b+12)
 or (id_etudiant between b+1 and b+12 and id_groupe not between b+1 and b+6);
 if n<>0 then raise_application_error(-20983,'Inscription externe detectee.'); end if;
 delete from historique_inscriptions where id_inscription in (select id_inscription from inscriptions where id_groupe between b+1 and b+6 and id_etudiant between b+1 and b+12);
 delete from inscriptions where id_groupe between b+1 and b+6 and id_etudiant between b+1 and b+12;
 delete from groupes where id_groupe between b+1 and b+6;
 delete from ateliers where id_atelier between b+1 and b+2;
 delete from etudiants where id_etudiant between b+1 and b+12;
 commit;
exception when others then rollback to avant_nettoyage; raise;
end;
/
