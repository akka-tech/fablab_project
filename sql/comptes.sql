create table comptes (
 email varchar2(254) primary key,
 mot_de_passe varchar2(180) not null,
 role varchar2(12) not null check (role in ('ETUDIANT','RESPONSABLE')),
 id_etudiant number unique references etudiants(id_etudiant),
 constraint ck_compte_etudiant check (
   (role='ETUDIANT' and id_etudiant is not null) or
   (role='RESPONSABLE' and id_etudiant is null)
 )
);
