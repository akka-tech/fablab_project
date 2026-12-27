-- Seul le sel est transmis au service de connexion pour le calcul scrypt.
create or replace procedure sel_connexion(p_email varchar2,p_sel out varchar2) authid definer as
begin
  select substr(mot_de_passe,1,32) into p_sel from comptes where email=courriel(p_email);
exception when no_data_found then
  p_sel := lower(rawtohex(sys_guid()));
end;
/

create or replace procedure session_web(p_jeton varchar2,p_rows out sys_refcursor) authid definer as
begin
  open p_rows for
    select c.email "email", c.role "role", c.id_etudiant "studentId",
           coalesce(e.prenom,'Responsable') "name"
      from sessions_web s join comptes c on c.email=s.email
      left join etudiants e on e.id_etudiant=c.id_etudiant
     where s.jeton=p_jeton and s.expiration>systimestamp;
end;
/

create or replace procedure ouvrir_session(
  p_jeton varchar2,p_email varchar2,p_hash varchar2,p_rows out sys_refcursor
) authid definer as
  v_email comptes.email%type;
begin
  select email into v_email from comptes
   where email=courriel(p_email) and mot_de_passe=p_hash;
  delete from sessions_web where expiration<=systimestamp;
  insert into sessions_web(jeton,email,expiration)
    values(p_jeton,v_email,systimestamp + interval '8' hour);
  session_web(p_jeton,p_rows);
exception when no_data_found then
  raise_application_error(-20012,'Identifiants incorrects');
end;
/
create or replace procedure fermer_session(p_jeton varchar2) authid definer as
begin
  delete from sessions_web where jeton=p_jeton;
end;
/
