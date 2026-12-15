declare
  l_status varchar2(20);
  l_student etudiants.id_etudiant%type;
  e_duplicate_registration exception;
  pragma exception_init(e_duplicate_registration, -20003);
begin
  if :P4_ID_GROUPE is null then
    raise_application_error(-20010, 'Choisissez un groupe depuis Ateliers.');
  end if;

  if apex_acl.has_user_role(:APP_ID, :APP_USER, 'ADMINISTRATOR') then
    l_student := :P4_ID_ETUDIANT;
  else
    select min(id_etudiant)
      into l_student
      from etudiants
     where upper(email) = upper(:APP_USER)
    having count(*) = 1;

    if :P4_ID_ETUDIANT is null or l_student <> :P4_ID_ETUDIANT then
      raise_application_error(-20011, 'Compte étudiant incorrect.');
    end if;
  end if;

  if l_student is null then
    raise_application_error(-20012, 'Sélectionnez un étudiant.');
  end if;

  pkg_fablab_inscriptions.inscrire_etudiant(l_student, :P4_ID_GROUPE, l_status);
  apex_application.g_print_success_message :=
    case l_status
      when 'CONFIRMEE' then 'Inscription confirmée.'
      else 'Groupe complet. Inscription sur liste d’attente.'
    end;
exception
  when e_duplicate_registration then
    apex_error.add_error(
      p_message => 'Une inscription existe déjà pour ce groupe. Consultez Mes inscriptions pour voir son statut.',
      p_display_location => apex_error.c_inline_in_notification,
      p_ignore_ora_error => true
    );
  when no_data_found then
    raise_application_error(-20013, 'Contactez le responsable pour associer votre compte étudiant.');
end;
