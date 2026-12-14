"""Oracle XE integration test. Uses an isolated, temporary no-login schema in XEPDB1."""
import subprocess, uuid, os, pathlib, time
root=pathlib.Path(__file__).resolve().parents[1]
schema="FAB_TEST_"+uuid.uuid4().hex[:12].upper()
env=dict(os.environ,NLS_LANG="AMERICAN_AMERICA.AL32UTF8")
def run(text):
    sql="whenever sqlerror exit failure rollback\nset feedback off\nset define off\nset serveroutput on\nalter session set container=XEPDB1;\nset serveroutput on\n"+text+"\nexit\n"
    p=subprocess.run(['sqlplus','-L','-s','/ as sysdba'],input=sql,encoding='utf-8',env=env,capture_output=True,timeout=50)
    if p.returncode or 'ORA-' in p.stdout or 'SP2-' in p.stdout: raise RuntimeError(p.stdout+p.stderr)
    return p.stdout.strip()
prefix=f"alter session set current_schema={schema};\n"
run(f"create user {schema} no authentication quota 10M on users;")
try:
    install='\n'.join((root/file).read_text(encoding='utf-8-sig') for file in ['tables.sql','vues.sql','procedures_inscriptions.sql','fonctions.sql','trigger_journalisation.sql','tests/smoke.sql','tests/demo_vide.sql'])
    print(run(prefix+install+"""
declare n number;
begin
  select count(*) into n from groupes where date_atelier-trunc(date_atelier,'IW')=5;
  if n<>9 then raise_application_error(-20989,'Expected nine Saturday groups');end if;
  select count(*) into n from v_attente;
  if n<>2 then raise_application_error(-20988,'Expected two waiting students');end if;
  dbms_output.put_line('PASS demo');
end;
/
insert into ateliers(id_atelier,titre) values(9001,'Concurrency');
update groupes set id_groupe=9001,capacite=1 where id_atelier=9001 and nom_groupe='Groupe A';
insert into etudiants values(9001,'A','Test','a@example.invalid','Test');
insert into etudiants values(9002,'B','Test','b@example.invalid','Test');
commit;
"""))

    def script(name): return (root/'tests'/name).read_text(encoding='utf-8-sig')
    seed=script('FABLAB_demo_217655.sql')
    clean=script('retirer_demo_217655.sql')
    print(run(prefix+seed))
    try: run(prefix+seed)
    except RuntimeError as ex: assert 'ORA-20971' in str(ex),ex
    else: raise AssertionError('duplicates')
    print('PASS repeated import refused')
    print(run(prefix+clean+'\nselect count(*) from ateliers;'))
    print(run(prefix+seed))
    from concurrent.futures import ThreadPoolExecutor
    with ThreadPoolExecutor(2) as workers:
        a=workers.submit(run,prefix+"""
declare s varchar2(20);
begin
 inscrire_etudiant(21765511,21765502,s);
 dbms_output.put_line('A '||sys_context('USERENV','SID')||' '||s);
 dbms_session.sleep(7);
 commit;
end;
/
""")
        time.sleep(2)
        b=workers.submit(run,prefix+"""
declare s varchar2(20); t number:=dbms_utility.get_time;
begin
 inscrire_etudiant(21765512,21765502,s);
 dbms_output.put_line('B '||sys_context('USERENV','SID')||' '||s||' wait_cs='||(dbms_utility.get_time-t));
 commit;
end;
/
""")
        ra,rb=a.result(),b.result()
        print(ra,rb)
        assert 'CONFIRMEE' in ra and 'EN_ATTENTE' in rb and int(rb.split('wait_cs=')[1])>150
    print(run(prefix+"""
declare i number; n number;
begin
 select id_inscription into i from inscriptions where id_etudiant=21765511 and statut='CONFIRMEE';
 annuler_inscription(i,21765511);
 select count(*) into n from inscriptions x join historique_inscriptions h on x.id_inscription=h.id_inscription
 where x.id_etudiant=21765512 and x.statut='CONFIRMEE' and h.operation='PROMOTION';
 if n<>1 or places_disponibles(21765502)<>0 then raise_application_error(-20990,'Promotion failed');end if;
 commit;
 dbms_output.put_line('PASS promotion and audit');
end;
/
"""))
finally:
    run(f"drop user {schema} cascade;")
