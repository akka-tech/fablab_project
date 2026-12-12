
CREATE TABLE ETUDIANTS (
    id_etudiant NUMBER PRIMARY KEY,
    nom VARCHAR2(50) NOT NULL,
    prenom VARCHAR2(50) NOT NULL,
    email VARCHAR2(100) UNIQUE NOT NULL,
    filiere VARCHAR2(100)
);

CREATE TABLE ATELIERS (
    id_atelier NUMBER PRIMARY KEY,
    titre VARCHAR2(150) NOT NULL,
    date_creation DATE DEFAULT SYSDATE NOT NULL
);

CREATE TABLE GROUPES (
    id_groupe NUMBER PRIMARY KEY,
    id_atelier NUMBER NOT NULL,
    nom_groupe VARCHAR2(50) NOT NULL,
    date_atelier DATE NOT NULL,
    capacite NUMBER NOT NULL,
    statut VARCHAR2(10) DEFAULT 'ouvert' NOT NULL,

    CONSTRAINT fk_groupe_atelier
        FOREIGN KEY (id_atelier)
        REFERENCES ATELIERS(id_atelier),

    CONSTRAINT ck_capacite
        CHECK (capacite > 0),

    CONSTRAINT ck_statut_groupe
        CHECK (statut IN ('ouvert', 'ferme')),

    CONSTRAINT uq_groupe_atelier
        UNIQUE (id_atelier, nom_groupe, date_atelier)
);

CREATE TABLE INSCRIPTIONS (
    id_inscription NUMBER PRIMARY KEY,
    id_etudiant NUMBER NOT NULL,
    id_groupe NUMBER NOT NULL,
    date_demande TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    statut VARCHAR2(10) NOT NULL,

    CONSTRAINT fk_inscription_etudiant
        FOREIGN KEY (id_etudiant)
        REFERENCES ETUDIANTS(id_etudiant),

    CONSTRAINT fk_inscription_groupe
        FOREIGN KEY (id_groupe)
        REFERENCES GROUPES(id_groupe),

    CONSTRAINT ck_statut_inscription
        CHECK (statut IN ('CONFIRMEE', 'ATTENTE', 'ANNULEE'))
);

CREATE TABLE HISTORIQUE_INSCRIPTIONS (
    id_historique NUMBER PRIMARY KEY,
    id_inscription NUMBER NOT NULL,
    ancien_statut VARCHAR2(10),
    nouveau_statut VARCHAR2(10),
    date_operation TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    operation VARCHAR2(50),

    CONSTRAINT fk_historique_inscription
        FOREIGN KEY (id_inscription)
        REFERENCES INSCRIPTIONS(id_inscription)
);

CREATE INDEX idx_groupes_atelier
ON GROUPES(id_atelier);

CREATE INDEX idx_inscriptions_groupe_statut
ON INSCRIPTIONS(id_groupe, statut, date_demande);

CREATE INDEX idx_inscriptions_etudiant
ON INSCRIPTIONS(id_etudiant);

CREATE INDEX idx_historique_inscription
ON HISTORIQUE_INSCRIPTIONS(id_inscription);
