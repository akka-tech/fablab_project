declare
  g number; other_group number; a number; s varchar2(20); n number; first_id number; next_id number;
  type ids is table of number index by pls_integer;
  e ids;
  procedure check_ok(b boolean,msg varchar2) is
  begin
    if b is null or not b then raise_application_error(-20991,msg); end if;
  end;
begin
  savepoint fablab_test;
  insert into ateliers(titre,date_creation) values('Test temporaire',date '2026-12-19')
    returning id_atelier into a;
  select count(*) into n from groupes where id_atelier=a and date_atelier=date '2026-12-26'
    and capacite=12 and statut='OUVERT' and nom_groupe in ('Groupe A','Groupe B','Groupe C');
  check_ok(n=3,'Creation automatique des trois groupes du samedi');
  update groupes set capacite=1 where id_atelier=a and nom_groupe='Groupe A'
    returning id_groupe into g;
  for k in 1..4 loop
    insert into etudiants(nom,prenom,email,filiere) values('Test','Test',rawtohex(sys_guid())||'@example.invalid','Test') returning id_etudiant into n;
    e(k):=n;
    if k<=3 then
      inscrire_etudiant(n,g,s);
      check_ok(s=case when k=1 then 'CONFIRMEE' else 'EN_ATTENTE' end,'statut');
    end if;
  end loop;
  select id_inscription into first_id from inscriptions where id_etudiant=e(1) and id_groupe=g;
  select id_inscription into next_id from inscriptions where id_etudiant=e(2) and id_groupe=g;
  check_ok(position_attente(next_id)=1 and places_disponibles(g)=0,'file');
  begin inscrire_etudiant(e(1),g,s); raise_application_error(-20992,'doublon');
  exception when others then if sqlcode<>-20003 then raise; end if; end;
  select id_groupe into other_group from groupes where id_atelier=a and nom_groupe='Groupe B';
  for k in 1..2 loop
    begin
      inscrire_etudiant(e(k),other_group,s);
      raise_application_error(-20995,'Inscription active acceptee dans deux groupes');
    exception when others then if sqlcode<>-20007 then raise; end if; end;
  end loop;
  begin annuler_inscription(first_id,e(2)); raise_application_error(-20993,'proprietaire');
  exception when others then if sqlcode<>-20006 then raise; end if; end;
  savepoint avant_retrait;
  pkg_fablab_inscriptions.modifier_groupe(g,'2026-12-26',2,'OUVERT');
  select count(*) into n from inscriptions where id_inscription=next_id and statut='CONFIRMEE';
  check_ok(n=1 and places_disponibles(g)=0,'Promotion FIFO apres augmentation');
  begin
    pkg_fablab_inscriptions.modifier_groupe(g,'2026-12-26',1,'OUVERT');
    raise_application_error(-20996,'Reduction sous les confirmations acceptee');
  exception when others then if sqlcode<>-20009 then raise; end if; end;
  begin
    pkg_fablab_inscriptions.modifier_groupe(g,'2026-12-26',0,'OUVERT');
    raise_application_error(-20997,'Capacite nulle acceptee');
  exception when others then if sqlcode<>-20008 then raise; end if; end;
  rollback to avant_retrait;
  check_ok(position_attente(next_id)=1,'Rollback de la promotion apres augmentation');
  annuler_inscription(first_id,e(1));
  begin inscrire_etudiant(e(1),g,s); raise_application_error(-20998,'Reinscription apres retrait');
  exception when others then if sqlcode<>-20003 then raise; end if; end;
  begin pkg_fablab_inscriptions.supprimer_atelier(a); raise_application_error(-20999,'Suppression avec historique');
  exception when others then if sqlcode<>-2292 then raise; end if; end;
  select count(*) into n from historique_inscriptions where id_inscription=next_id and operation='PROMOTION';
  check_ok(n=1 and position_attente(next_id) is null and places_disponibles(g)=0,'promotion');
  select count(*) into n from v_attente where id_groupe=g and position=1;
  check_ok(n=1,'rang');
  rollback to avant_retrait;
  check_ok(position_attente(next_id)=1,'rollback');
  annuler_inscription(next_id,e(2));
  inscrire_etudiant(e(2),other_group,s);
  check_ok(s='CONFIRMEE','Changement de groupe apres desistement');
  select count(*) into n from inscriptions where id_groupe=g and statut='CONFIRMEE';
  check_ok(n=1,'retrait attente');
  update groupes set statut='FERME' where id_groupe=g;
  begin inscrire_etudiant(e(4),g,s); raise_application_error(-20994,'fermeture');
  exception when others then if sqlcode<>-20002 then raise; end if; end;
  rollback to fablab_test;
  select count(*) into n from groupes where id_atelier=a;
  check_ok(n=0,'Les groupes sont annules avec leur atelier');
  dbms_output.put_line('FABLAB OK - tests annules');
exception when others then rollback to fablab_test; raise;
end;
/
