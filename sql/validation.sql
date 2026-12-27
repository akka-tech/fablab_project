create or replace function champ_requis(p_valeur varchar2,p_limite number)
return varchar2 authid definer is
  v_texte varchar2(32767) := regexp_replace(p_valeur,'^[[:space:]]+|[[:space:]]+$','');
begin
  if v_texte is null or lengthb(v_texte)>p_limite then
    raise_application_error(-20013,'Champ vide ou trop long');
  end if;
  return v_texte;
end;
/
create or replace function courriel(p_email varchar2) return varchar2 authid definer is
  v_email varchar2(254) := lower(champ_requis(p_email,254));
begin
  if not regexp_like(v_email,'^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$') then
    raise_application_error(-20014,'Adresse e-mail invalide');
  end if;
  return v_email;
end;
/
