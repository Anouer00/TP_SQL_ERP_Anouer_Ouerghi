/* PROJET ERP - SCRIPT 01 : SCHEMA RELATIONNEL
   Auteur : Anouer OUERGHI
   Description : Création des tables initiales avec contraintes fortes.
   On repart d'une base propre à chaque lancement.
*/

-- 1. Nettoyage (Ordre inverse des dépendances pour éviter les erreurs FK)
DROP TABLE IF EXISTS audit_log CASCADE;
DROP TABLE IF EXISTS invoice_line CASCADE;
DROP TABLE IF EXISTS invoice CASCADE;
DROP TABLE IF EXISTS salary_history CASCADE;
DROP TABLE IF EXISTS employee_project CASCADE;
DROP TABLE IF EXISTS project CASCADE;
DROP TABLE IF EXISTS employee CASCADE;
DROP TABLE IF EXISTS department CASCADE;

-- Suppression des types ENUM si existants
DROP TYPE IF EXISTS invoice_status_type;


-- 2. Création des Types personnalisés (Plus propre que des VARCHAR partout)
CREATE TYPE invoice_status_type AS ENUM ('DRAFT', 'VALIDATED', 'PAID', 'CANCELLED');


-- 3. Tables Référentielles (Départements & Projets)

CREATE TABLE department (
    dept_id SERIAL PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE, -- Pas deux départements avec le même nom
    location VARCHAR(100)
);

CREATE TABLE project (
    project_id SERIAL PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    start_date DATE DEFAULT CURRENT_DATE,
    end_date DATE,
    budget NUMERIC(12, 2) CHECK (budget > 0), -- Le budget doit être positif
    is_active BOOLEAN DEFAULT TRUE,
    CHECK (end_date >= start_date) -- Cohérence temporelle
);


-- 4. Table Employés (Cœur du système)

CREATE TABLE employee (
    emp_id SERIAL PRIMARY KEY,
    first_name VARCHAR(50) NOT NULL,
    last_name VARCHAR(50) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL, -- Email unique obligatoire pour le login
    hire_date DATE DEFAULT CURRENT_DATE,
    current_salary NUMERIC(10, 2) CHECK (current_salary >= 0),
    dept_id INT REFERENCES department(dept_id) ON DELETE SET NULL
    -- Si on supprime un département, l'employé reste mais sans département (SET NULL)
);


-- 5. Tables de Liaison et Historique

-- Qui travaille sur quel projet ?
CREATE TABLE employee_project (
    emp_id INT REFERENCES employee(emp_id) ON DELETE CASCADE,
    project_id INT REFERENCES project(project_id) ON DELETE CASCADE,
    assigned_date DATE DEFAULT CURRENT_DATE,
    role_on_project VARCHAR(50),
    PRIMARY KEY (emp_id, project_id) -- Clé composée : impossible d'affecter 2 fois le même employé au même projet
);

-- Historique des salaires (Pour la traçabilité RH)
CREATE TABLE salary_history (
    history_id SERIAL PRIMARY KEY,
    emp_id INT REFERENCES employee(emp_id) ON DELETE CASCADE,
    old_salary NUMERIC(10, 2),
    new_salary NUMERIC(10, 2),
    change_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    changed_by VARCHAR(50) -- Pour savoir qui a fait la modif (utilisateur système)
);


-- 6. Module Facturation (Finance)

CREATE TABLE invoice (
    invoice_id SERIAL PRIMARY KEY,
    client_name VARCHAR(100) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    status invoice_status_type DEFAULT 'DRAFT',
    total_amount NUMERIC(12, 2) DEFAULT 0 CHECK (total_amount >= 0)
);

CREATE TABLE invoice_line (
    line_id SERIAL PRIMARY KEY,
    invoice_id INT REFERENCES invoice(invoice_id) ON DELETE CASCADE,
    description VARCHAR(200) NOT NULL,
    quantity INT CHECK (quantity > 0),
    unit_price NUMERIC(10, 2) CHECK (unit_price >= 0),
    line_total NUMERIC(12, 2) GENERATED ALWAYS AS (quantity * unit_price) STORED -- Calcul auto
);


-- 7. Table Technique (Logs/Audit)
-- On stockera ici toutes les actions sensibles
CREATE TABLE audit_log (
    log_id SERIAL PRIMARY KEY,
    table_name VARCHAR(50),
    operation VARCHAR(10), -- INSERT, UPDATE, DELETE
    record_id INT,
    old_value TEXT,
    new_value TEXT,
    user_name VARCHAR(50),
    log_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Fin du script 01