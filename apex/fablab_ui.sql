create or replace view v_cartes_groupes as
select id_groupe,id_atelier,nom_groupe,date_atelier,
 places_disponibles || ' place(s) libre(s) sur ' || capacite capacite,
 case when statut='FERME' then 'Inscriptions closes' when places_disponibles=0 then 'Liste d’attente' else 'Ouvert' end statut
from v_groupes;

create or replace package fablab_ui as
  function accueil return clob;
  function responsable return clob;
  function choix(p_groupe number) return varchar2;
  procedure traiter;
end;
/
create or replace package body fablab_ui as
  function admin return boolean is
  begin
    return apex_acl.has_user_role(p_application_id=>apex_application.g_flow_id,
      p_user_name=>apex_application.g_user,p_role_static_id=>'ADMINISTRATOR');
  end;
  function moi return number is
    n number;
  begin
    select case when count(*)=1 then min(id_etudiant) end into n
    from etudiants where upper(email)=upper(apex_application.g_user);
    return n;
  end;
  function h(s varchar2) return varchar2 is
  begin return apex_escape.html(s); end;
  function choix(p_groupe number) return varchar2 is
    s varchar2(4000);
  begin
    select apex_escape.html(a.titre)||' · '||apex_escape.html(g.nom_groupe)||' · '||to_char(g.date_atelier,'DD/MM/YYYY')||
      ' — '||apex_escape.html(g.statut)||' · '||apex_escape.html(g.capacite) into s
      from v_cartes_groupes g join ateliers a on a.id_atelier=g.id_atelier where g.id_groupe=p_groupe;
    if admin then
      return '<p><strong>'||s||'</strong></p><p><a href="'||h(apex_page.get_url(p_page=>10000))||'">Espace responsable</a></p>';
    end if;
    return '<p><strong>'||s||'</strong></p><p><a href="'||h(apex_page.get_url(p_page=>1))||'">Mes inscriptions</a></p>';
  exception when no_data_found then return '<p>Choisissez un groupe depuis Ateliers.</p>';
  end;

  procedure traiter is
    req varchar2(4000):=apex_application.g_request;
    op varchar2(40):=regexp_substr(req,'^[A-Z]+');
    idx pls_integer;
    id number;
    student number;
    capacity number;
    nb number;
    grp groupes%rowtype;
    dt date;
    procedure require_true(ok boolean,msg varchar2) is
    begin if ok is null or not ok then raise_application_error(-20020,msg); end if; end;
  begin
    if req is null or not regexp_like(req,'^(RETRAIT|ATELIER|SUPPRIMER|GROUPE|ETUDIANT)_[0-9]+_[0-9]+$') then return; end if;
    idx:=to_number(regexp_substr(req,'[0-9]+',1,1));
    id:=to_number(regexp_substr(req,'[0-9]+',1,2));
    if op='RETRAIT' then
      student:=moi;
      if apex_application.g_flow_step_id=10000 and admin then select id_etudiant into student from inscriptions where id_inscription=id; end if;
      require_true(student is not null,'Compte étudiant non associé.');
      pkg_fablab_inscriptions.annuler_inscription(id,student);
      apex_application.g_print_success_message:='Désistement enregistré. La liste d’attente est à jour.';
      return;
    end if;
    require_true(apex_application.g_flow_step_id=10000 and admin,'Accès réservé au responsable.');
    if op='ATELIER' then
      require_true(trim(apex_application.g_f01(idx)) is not null,'Indiquez le titre.');
      if id=0 then insert into ateliers(titre) values(trim(apex_application.g_f01(idx)));
      else update ateliers set titre=trim(apex_application.g_f01(idx)) where id_atelier=id; end if;
    elsif op='SUPPRIMER' then
      select id_atelier into nb from ateliers where id_atelier=id for update;
      select count(*) into nb from inscriptions i join groupes g on g.id_groupe=i.id_groupe
       where g.id_atelier=id;
      require_true(nb=0,'Suppression impossible tant que des inscriptions existent.');
      delete from groupes where id_atelier=id;
      delete from ateliers where id_atelier=id;
    elsif op='ETUDIANT' then
      require_true(trim(apex_application.g_f07(idx)) is not null and trim(apex_application.g_f08(idx)) is not null
        and regexp_like(trim(apex_application.g_f09(idx)),'^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$')
        and trim(apex_application.g_f10(idx)) is not null,'Renseignez le nom, le prénom, une adresse valide et la filière.');
      select count(*) into nb from etudiants where upper(email)=upper(trim(apex_application.g_f09(idx))) and id_etudiant<>id;
      require_true(nb=0,'Adresse déjà utilisée.');
      if id=0 then
        insert into etudiants(nom,prenom,email,filiere) values(trim(apex_application.g_f07(idx)),trim(apex_application.g_f08(idx)),lower(trim(apex_application.g_f09(idx))),trim(apex_application.g_f10(idx)));
      else
        update etudiants set nom=trim(apex_application.g_f07(idx)),prenom=trim(apex_application.g_f08(idx)),
          email=lower(trim(apex_application.g_f09(idx))),filiere=trim(apex_application.g_f10(idx)) where id_etudiant=id;
      end if;
    elsif op='GROUPE' then
      require_true(regexp_like(apex_application.g_f04(idx),'^[0-9]{1,6}$'),'Capacité entière requise.');
      capacity:=to_number(apex_application.g_f04(idx));
      require_true(capacity>0,'Capacité positive requise.');
      dt:=to_date(apex_application.g_f03(idx),'FXYYYY-MM-DD');
      select * into grp from groupes where id_groupe=id for update;
      require_true(dt-trunc(dt,'IW')=5 or dt=trunc(grp.date_atelier),'Sélectionnez un samedi.');
      require_true(apex_application.g_f05(idx) in ('OUVERT','FERME'),'Statut invalide.');
      select count(*) into nb from inscriptions where id_groupe=id and statut='CONFIRMEE';
      require_true(capacity>=nb,'Capacité inférieure aux inscriptions confirmées.');
      update groupes set date_atelier=dt+(grp.date_atelier-trunc(grp.date_atelier)),
        capacite=capacity,statut=apex_application.g_f05(idx) where id_groupe=id;
      if capacity>grp.capacite then
        update inscriptions set statut='CONFIRMEE' where id_inscription in
          (select id_inscription from v_attente where id_groupe=id and position<=capacity-nb);
      end if;
    end if;
    apex_application.g_print_success_message:='Modifications enregistrées.';
  exception when dup_val_on_index then raise_application_error(-20021,'Cette entrée existe déjà.');
  end;

  function afficher(p_responsable boolean) return clob is
    page_html clob;
    me number:=moi; show_all number:=0;
    k number:=0;
    procedure add_html(s varchar2) is begin page_html:=page_html||s; end;
    function field(i number,label varchar2,val varchar2,typ varchar2 default 'text') return varchar2 is
    begin return '<label>'||label||'<input type="'||typ||'" name="f'||to_char(i,'FM00')||'" value="'||h(val)||'"></label>'; end;
    function action(op varchar2,id number,txt varchar2) return varchar2 is
    begin return '<button type="button" class="t-Button fb-act" data-op="'||op||'_'||k||'_'||id||'">'||txt||'</button>'; end;
    procedure registrations(all_rows boolean) is
      cnt number:=0;
    begin
      for r in (select i.id_inscription,i.id_etudiant,i.statut,a.titre,g.nom_groupe,g.date_atelier,
        e.nom,e.prenom,w.position from inscriptions i join groupes g on g.id_groupe=i.id_groupe
        join ateliers a on a.id_atelier=g.id_atelier join etudiants e on e.id_etudiant=i.id_etudiant
        left join v_attente w on w.id_inscription=i.id_inscription
        where i.id_etudiant=me or show_all=1
        order by a.titre,g.id_groupe,i.statut,w.position,i.date_demande,i.id_inscription) loop
        cnt:=cnt+1;
        add_html('<div class="fb-row"><strong>'||h(r.titre)||' · '||h(r.nom_groupe)||'</strong><span>'||
          to_char(r.date_atelier,'DD/MM/YYYY')||'</span>'||case when all_rows then '<span>'||h(r.prenom||' '||r.nom)||'</span>' end||
          '<b>'||case r.statut when 'CONFIRMEE' then 'Confirmée' when 'ATTENTE' then 'Attente · rang '||r.position else 'Annulée' end||'</b>'||
          case when r.statut<>'ANNULEE' then action('RETRAIT',r.id_inscription,'Se désister') end||'</div>');
      end loop;
      if cnt=0 then add_html('<p>Aucune inscription pour le moment.</p>'); end if;
    end;
  begin
    if p_responsable and not admin then
      raise_application_error(-20020,'Accès réservé au responsable.');
    end if;
    add_html(q'~<style>
    .fb{max-width:1160px;margin:0 auto;padding:8px 0 24px}.fb h2{font-size:1.35rem;font-weight:650;margin:22px 0 12px}
    .fb details{border-top:1px solid #8d9ba655;padding:14px 0}.fb summary::before{content:"+";display:inline-block;width:1.5em}.fb details[open]>summary::before{content:"−"}.fb summary{font-size:1.05rem;font-weight:600;cursor:pointer;padding:6px 0}
    .fb-row{display:flex;align-items:end;gap:12px;flex-wrap:wrap;padding:14px 0;border-bottom:1px solid #8d9ba632}
    .fb-row strong,.fb-row label{flex:1 1 135px}.fb-row label{font-size:.8rem;display:grid;gap:5px}
    .fb-row input,.fb-row select{width:100%;min-width:0;border:1px solid #8393a3;border-radius:5px;background:transparent;color:inherit;padding:7px;font-size:.95rem}
    .fb-row option{color:#172936;background:white}.fb .t-Button{padding:11px 14px;border-radius:5px}.fb b{font-weight:600}
    .fb meter{width:130px;height:20px}.fb-row span{padding:0 4px}.fb p{line-height:1.5}
    </style><section class="fb">~');
    if not p_responsable then
      if admin then
        add_html('<a class="t-Button t-Button--hot" href="'||h(apex_page.get_url(p_page=>10000))||'">Ouvrir l’espace responsable</a>');
      else
        add_html('<a class="t-Button t-Button--hot" href="'||h(apex_page.get_url(p_page=>2))||'">Voir les ateliers</a><h2>Mes inscriptions</h2>');
        if me is null then
          add_html('<p>Pour accéder à vos inscriptions, le responsable doit associer votre adresse de connexion à une fiche étudiant.</p>');
        else
          registrations(false);
        end if;
      end if;
    else
      add_html('<a class="t-Button" href="'||h(apex_page.get_url(p_page=>2))||'">Inscrire un étudiant</a>');
      add_html('<h2>Espace responsable</h2><details open><summary>Participation et places disponibles</summary>');
      for a in (select a.titre,a.id_atelier,count(i.id_inscription) total from ateliers a left join groupes g on a.id_atelier=g.id_atelier
        left join inscriptions i on i.id_groupe=g.id_groupe group by a.titre,a.id_atelier order by total desc,a.titre) loop
        add_html('<h3>'||h(a.titre)||' · '||a.total||' demande(s), annulations comprises</h3>');
        for g in (select v.*,(select count(*) from v_attente w where w.id_groupe=v.id_groupe) attente from v_groupes v where id_atelier=a.id_atelier order by nom_groupe) loop
          add_html('<div class="fb-row"><strong>'||apex_escape.html(g.nom_groupe)||' · '||to_char(g.date_atelier,'DD/MM/YYYY')||'</strong><span>'||apex_escape.html(g.statut)||
          '</span><span>'||g.places_disponibles||' / '||g.capacite||' libres</span><span>'||g.attente||' en attente</span><meter max="'||g.capacite||'" value="'||
          (g.capacite-g.places_disponibles)||'"></meter><b>'||round(100*(g.capacite-g.places_disponibles)/g.capacite)||' %</b></div>');
        end loop;
      end loop;
      add_html('</details><details><summary>Inscriptions, liste d’attente et désistements</summary>');
      show_all:=1;
      registrations(true);
      add_html('</details><details><summary>Ateliers</summary>');
      for a in (select id_atelier id,titre from ateliers union all select 0,null from dual order by 1) loop
        k:=k+1;
        add_html('<div class="fb-row">'||field(1,'Titre',a.titre)||action('ATELIER',a.id,case when a.id=0 then 'Ajouter' else 'Enregistrer' end)||
        case when a.id<>0 then action('SUPPRIMER',a.id,'Supprimer') end||'</div>');
      end loop;
      add_html('</details><details><summary>Groupes et clôture des inscriptions</summary>');
      k:=0;
      for g in (select g.*, a.titre from groupes g join ateliers a on a.id_atelier=g.id_atelier
                 order by a.titre,g.nom_groupe) loop
        k:=k+1;
        add_html('<div class="fb-row"><strong>'||h(g.titre)||' · '||h(g.nom_groupe)||'</strong>'||
          field(3,'Samedi',to_char(g.date_atelier,'YYYY-MM-DD'),'date')||
          field(4,'Capacité',g.capacite,'number')||'<label>Statut<select name="f05"><option>OUVERT</option><option'||
          case when g.statut='FERME' then ' selected' end||'>FERME</option></select></label>'||
          action('GROUPE',g.id_groupe,'Enregistrer')||'</div>');
      end loop;
      add_html('</details><details><summary>Étudiants</summary><p>Utilisez le courriel du compte APEX comme identifiant de connexion.</p>');
      k:=0;
      for e in (select id_etudiant id,nom,prenom,email,filiere from etudiants union all select 0,null,null,null,null from dual order by 1) loop
        k:=k+1;
        add_html('<div class="fb-row">'||field(7,'Nom',e.nom)||field(8,'Prénom',e.prenom)||field(9,'Courriel',e.email)||field(10,'Filière',e.filiere)||
          action('ETUDIANT',e.id,case when e.id=0 then 'Ajouter' else 'Enregistrer' end)||'</div>');
      end loop;
      add_html('</details>');
    end if;
    apex_javascript.add_onload_code(q'~apex.jQuery(document).off("click.fablab",".fb-act").on("click.fablab",".fb-act",function(){
      var r=this.getAttribute("data-op");
      if (/^(RETRAIT|SUPPRIMER)_/.test(r)) {apex.message.confirm(r.startsWith("RETRAIT")?"Confirmer le désistement ?":"Supprimer cet atelier et ses groupes sans inscription ?",function(ok){if(ok)apex.submit({request:r,showWait:true});});}
      else apex.submit({request:r,showWait:true});
    });~');
    return page_html||'</section>';
  end;

  function accueil return clob is
  begin
    return afficher(false);
  end;

  function responsable return clob is
  begin
    return afficher(true);
  end;
end;
/
