declare
  n number;
begin
  select count(*) into n from all_objects where owner='FABLAB_WEB' and status='INVALID'
    and object_name in ('COURRIEL','CHAMP_REQUIS','ESPACE_ETUDIANT','ESPACE_RESPONSABLE','VERIFIER_ACCES','SEL_CONNEXION','LISTE_ATELIERS','SESSION_WEB',
                        'V_INSCRIPTIONS_WEB','GROUPES_ATELIER','OUVRIR_SESSION','FERMER_SESSION','PKG_FABLAB_INSCRIPTIONS');
  if n>0 then raise_application_error(-20998,'Verifier les erreurs de compilation dans ALL_ERRORS'); end if;
end;
/
