-- Fonction privée du schéma. Le rôle est relu à chaque opération.
create or replace function verifier_acces(p_jeton varchar2,p_role varchar2)
return number authid definer as
  v_etudiant comptes.id_etudiant%type;
begin
  select c.id_etudiant into v_etudiant
    from sessions_web s join comptes c on c.email=s.email
   where s.jeton=p_jeton and s.expiration>systimestamp and (p_role is null or c.role=p_role);
  return v_etudiant;
exception when no_data_found then
  raise_application_error(-20011,'Acces refuse');
end;
/
