/* PROJET ERP - SCRIPT 03 : SECURITE & ROLES
   Auteur : Anouer OUERGHI
   Description : Définition des rôles et principe de moindre privilège.
   On masque les salaires pour les utilisateurs non-RH.
*/

-- ==============================================================================
-- 1. Nettoyage des rôles (Pour pouvoir rejouer le script sans erreur)
-- ==============================================================================
-- Note : On utilise un bloc DO pour éviter l'erreur "Role does not exist"
DO $$
BEGIN
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'erp_admin') THEN DROP ROLE erp_admin; END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'erp_hr') THEN DROP ROLE erp_hr; END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'erp_app') THEN DROP ROLE erp_app; END IF;
    IF EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'erp_readonly') THEN DROP ROLE erp_readonly; END IF;
END $$;


-- ==============================================================================
-- 2. Création des Rôles (Les Profils Métier)
-- ==============================================================================

-- Admin : Peut tout casser (DDL rights)
CREATE ROLE erp_admin WITH LOGIN PASSWORD 'admin123' CREATEDB;

-- Application Backend : L'utilisateur technique utilisé par l'API (Java/Python)
CREATE ROLE erp_app WITH LOGIN PASSWORD 'app_secure_pass';

-- RH (Ressources Humaines) : Peut voir et modifier les salaires
CREATE ROLE erp_hr WITH LOGIN PASSWORD 'hr_secret';

-- Auditeur / Stagiaire : Lecture seule, sans voir les données sensibles
CREATE ROLE erp_readonly WITH LOGIN PASSWORD 'guest';


-- ==============================================================================
-- 3. Mise en place des permissions (Least Privilege)
-- ==============================================================================

-- A. Rôle READONLY : Accès restreint via des VUES SÉCURISÉES
-- On ne donne PAS l'accès direct à la table 'employee' car elle contient les salaires.

CREATE OR REPLACE VIEW v_employee_public AS
SELECT emp_id, first_name, last_name, email, dept_id, hire_date
FROM employee; 
-- Remarque : La colonne 'current_salary' est volontairement exclue ici.

GRANT CONNECT ON DATABASE postgres TO erp_readonly; -- Adapter le nom de la base si besoin
GRANT USAGE ON SCHEMA public TO erp_readonly;
GRANT SELECT ON v_employee_public TO erp_readonly;
GRANT SELECT ON department, project, employee_project TO erp_readonly;
-- Interdiction formelle de voir la table audit_log ou salary_history


-- B. Rôle HR (Ressources Humaines)
-- Eux, ils ont besoin de voir l'argent.

GRANT CONNECT ON DATABASE postgres TO erp_hr;
GRANT USAGE ON SCHEMA public TO erp_hr;
GRANT SELECT, INSERT, UPDATE ON employee, salary_history TO erp_hr;
GRANT SELECT ON department TO erp_hr;
-- Les RH n'ont pas besoin de toucher aux factures (invoices), donc on ne donne rien.


-- C. Rôle APP (Le Backend)
-- L'application a besoin d'écrire partout (CRUD standard)

GRANT CONNECT ON DATABASE postgres TO erp_app;
GRANT USAGE ON SCHEMA public TO erp_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO erp_app;
-- IMPORTANT : Ne pas oublier les séquences pour les auto-incréments (SERIAL)
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO erp_app;


-- ==============================================================================
-- 4. Sécurité Avancée : SECURITY DEFINER
-- ==============================================================================
/* Cas pratique : Un manager veut valider une facture sans avoir les droits 
   d'écriture directs sur la table 'invoice'. On passe par une fonction.
*/

CREATE OR REPLACE FUNCTION fn_validate_invoice_secure(p_invoice_id INT)
RETURNS VOID AS $$
BEGIN
    UPDATE invoice 
    SET status = 'VALIDATED' 
    WHERE invoice_id = p_invoice_id;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER; 
-- SECURITY DEFINER = La fonction s'exécute avec les droits du CRÉATEUR (moi),
-- pas ceux de l'utilisateur qui l'appelle.

-- On donne le droit d'exécuter cette fonction à l'app
GRANT EXECUTE ON FUNCTION fn_validate_invoice_secure(INT) TO erp_app;

-- Fin du script 03