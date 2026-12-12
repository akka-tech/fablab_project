INSERT INTO ETUDIANTS VALUES
(101, 'Alami', 'Youssef', 'youssef@test.ma', 'DevOps');

INSERT INTO ETUDIANTS VALUES
(102, 'Bennani', 'Sara', 'sara@test.ma', 'Informatique');

INSERT INTO ETUDIANTS VALUES
(103, 'Idrissi', 'Amine', 'amine@test.ma', 'DevOps');

INSERT INTO ETUDIANTS VALUES
(104, 'Tazi', 'Salma', 'salma@test.ma', 'Informatique');

INSERT INTO ETUDIANTS VALUES
(105, 'El Fassi', 'Omar', 'omar@test.ma', 'DevOps');

INSERT INTO ETUDIANTS VALUES
(106, 'Mansouri', 'Imane', 'imane@test.ma', 'Informatique');

INSERT INTO ETUDIANTS VALUES
(107, 'Alaoui', 'Hamza', 'hamza@test.ma', 'DevOps');

INSERT INTO ETUDIANTS VALUES
(108, 'Karimi', 'Nadia', 'nadia@test.ma', 'Informatique');


-- 2. ATELIERS

INSERT INTO ATELIERS VALUES
(101, 'Anatomie d''un ordinateur', SYSDATE);

INSERT INTO ATELIERS VALUES
(102, 'Installer un systeme d''exploitation', SYSDATE);


-- 3. GROUPES

-- Atelier 101 : 3 groupes

INSERT INTO GROUPES VALUES
(101, 101, 'Groupe A',
 DATE '2027-01-09', 2, 'ouvert');

INSERT INTO GROUPES VALUES
(102, 101, 'Groupe B',
 DATE '2027-01-09', 2, 'ouvert');

INSERT INTO GROUPES VALUES
(103, 101, 'Groupe C',
 DATE '2027-01-09', 3, 'ouvert');


-- Atelier 102 : 3 groupes

INSERT INTO GROUPES VALUES
(104, 102, 'Groupe A',
 DATE '2027-01-16', 2, 'ouvert');

INSERT INTO GROUPES VALUES
(105, 102, 'Groupe B',
 DATE '2027-01-16', 3, 'ouvert');

INSERT INTO GROUPES VALUES
(106, 102, 'Groupe C',
 DATE '2027-01-16', 3, 'ouvert');


-- 4. INSCRIPTIONS

-- Groupe 101 : 1 confirme, 1 place libre

INSERT INTO INSCRIPTIONS VALUES
(101, 101, 101,
 TIMESTAMP '2027-01-01 09:00:00',
 'CONFIRMEE');


-- Groupe 102 : complet (2 places)

INSERT INTO INSCRIPTIONS VALUES
(102, 102, 102,
 TIMESTAMP '2027-01-01 09:10:00',
 'CONFIRMEE');

INSERT INTO INSCRIPTIONS VALUES
(103, 103, 102,
 TIMESTAMP '2027-01-01 09:20:00',
 'CONFIRMEE');


-- Groupe 102 : liste d'attente FIFO

INSERT INTO INSCRIPTIONS VALUES
(104, 104, 102,
 TIMESTAMP '2027-01-01 09:30:00',
 'ATTENTE');

INSERT INTO INSCRIPTIONS VALUES
(105, 105, 102,
 TIMESTAMP '2027-01-01 09:40:00',
 'ATTENTE');


-- Groupe 104 : 1 confirme

INSERT INTO INSCRIPTIONS VALUES
(106, 106, 104,
 TIMESTAMP '2027-01-01 10:00:00',
 'CONFIRMEE');


COMMIT;
