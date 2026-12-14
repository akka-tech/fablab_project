-- FABLAB 217655. Donnees fictives. Aucun compte de connexion cree.
declare
  base constant number:=21765500;
  names sys.odcivarchar2list:=sys.odcivarchar2list('Salma','Youssef','Imane','Amine','Sara','Mehdi','Lina','Omar','Aya','Rayan','Nora','Adam');
  family sys.odcivarchar2list:=sys.odcivarchar2list('Amrani','Bennani','El Fassi','Idrissi','Alami','Tazi','Mansouri','Alaoui','Berrada','Lahlou','Naji','Karimi');
  caps sys.odcinumberlist:=sys.odcinumberlist(2,3,4,3,5,4);
  n number; rid number;
  s varchar2(20);
  procedure book(e number,g number) is
  begin inscrire_etudiant(base+e,base+g,s); end;
  function reg(e number,g number) return number is
    x number;
  begin
    select id_inscription into x from inscriptions where id_etudiant=base+e and id_groupe=base+g;
    return x;
  end;
  procedure verify(ok boolean,label varchar2) is
  begin
    if ok is null or not ok then raise_application_error(-20970,label); end if;
    dbms_output.put_line('OK '||label);
  end;
begin
  savepoint debut_demo;
  select (select count(*) from ateliers where id_atelier between base+1 and base+2)
       + (select count(*) from groupes where id_groupe between base+1 and base+6)
       + (select count(*) from etudiants where id_etudiant between base+1 and base+12)
    into n from dual;
  if n<>0 then raise_application_error(-20971,'Demo deja chargee ou identifiants occupes. Aucun changement.'); end if;
  for i in 1..12 loop
    insert into etudiants(id_etudiant,nom,prenom,email,filiere)
    values(base+i,family(i)||' [TEST]',names(i),'fab217655.'||i||'@example.invalid',
      case mod(i,3) when 0 then 'DevOps' when 1 then 'Informatique' else 'Electronique' end);
  end loop;
  insert into ateliers(id_atelier,titre) values(base+1,'[TEST] Architecture et objets connectes');
  insert into ateliers(id_atelier,titre) values(base+2,'[TEST] Raspberry Pi et systemes embarques');
  for j in 1..6 loop
    update groupes
       set id_groupe=base+j, date_atelier=trunc(sysdate,'IW')+5+7*ceil(j/3), capacite=caps(j)
     where id_atelier=base+ceil(j/3) and nom_groupe='Groupe '||chr(65+mod(j-1,3));
    verify(sql%rowcount=1,'Groupe cree automatiquement');
  end loop;
  for i in 1..5 loop book(i,1); end loop;
  annuler_inscription(reg(1,1),base+1);
  book(6,2); book(7,2); book(8,3);
  update groupes set statut='FERME' where id_groupe=base+3;
  for i in 6..9 loop book(i,4); end loop;
  book(1,6); book(10,6);
  select count(*) into n from inscriptions where id_groupe between base+1 and base+6 and statut='CONFIRMEE';
  verify(n=10,'10 confirmations');
  select count(*) into n from v_attente where id_groupe between base+1 and base+6;
  verify(n=3 and position_attente(reg(4,1))=1 and position_attente(reg(5,1))=2 and position_attente(reg(9,4))=1,'3 en attente, ordre FIFO');
  rid:=reg(1,1); select count(*) into n from inscriptions where id_inscription=rid and statut='ANNULEE';
  verify(n=1,'annulation conservee');
  rid:=reg(3,1); select count(*) into n from historique_inscriptions where id_inscription=rid and operation='PROMOTION';
  verify(n=1,'promotion Imane journalisee');
  savepoint scenarios;
  book(11,2);
  verify(s='CONFIRMEE' and places_disponibles(base+2)=0,'derniere place Nora');
  book(12,2);
  verify(s='EN_ATTENTE' and position_attente(reg(12,2))=1,'Adam en attente');
  begin book(11,2); raise_application_error(-20972,'Doublon accepte');
  exception when others then if sqlcode<>-20003 then raise; end if; end;
  begin book(11,3); raise_application_error(-20973,'Groupe ferme accepte');
  exception when others then if sqlcode<>-20002 then raise; end if; end;
  begin annuler_inscription(reg(11,2),base+12); raise_application_error(-20974,'Retrait non autorise');
  exception when others then if sqlcode<>-20006 then raise; end if; end;
  annuler_inscription(reg(11,2),base+11);
  rid:=reg(12,2); select count(*) into n from inscriptions where id_inscription=rid and statut='CONFIRMEE';
  verify(n=1 and position_attente(reg(12,2)) is null,'promotion Adam');
  annuler_inscription(reg(2,1),base+2);
  verify(position_attente(reg(4,1)) is null and position_attente(reg(5,1))=1,'reclassement Sara');
  rollback to scenarios;
  select count(*) into n from historique_inscriptions h join inscriptions i on i.id_inscription=h.id_inscription
    where i.id_groupe between base+1 and base+6;
  verify(n=16 and places_disponibles(base+2)=1 and position_attente(reg(4,1))=1,'restauration et historique');
  dbms_output.put_line('FABLAB DEMO PASS');
  commit;
exception when others then rollback to debut_demo; raise;
end;
/
