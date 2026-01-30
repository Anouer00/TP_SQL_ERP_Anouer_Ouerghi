/* PROJET ERP - SCRIPT 05 : MAINTENANCE & AUDIT
   Auteur : Anouer OUERGHI
   Description : Outils pour la production (Logs automatiques, Purge, Détection d'anomalies).
*/

-- ==============================================================================
-- 1. Trigger d'Audit Générique
-- Ce trigger va enregistrer AUTOMATIQUEMENT tout changement (INSERT/UPDATE/DELETE)
-- dans la table 'audit_log'. Plus besoin de le faire à la main.
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_auto_audit()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO audit_log (table_name, operation, record_id, old_value, new_value, user_name)
    VALUES (
        TG_TABLE_NAME,               -- Nom de la table touchée
        TG_OP,                       -- Opération (INSERT, UPDATE, DELETE)
        COALESCE(NEW.emp_id, OLD.emp_id, NEW.invoice_id, OLD.invoice_id), -- Id dynamique (simplifié)
        ROW(OLD.*)::TEXT,            -- Ancienne valeur complète
        ROW(NEW.*)::TEXT,            -- Nouvelle valeur complète
        current_user                 -- Qui a fait ça ?
    );
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- On active l'espionnage sur les tables sensibles
CREATE TRIGGER trg_audit_employee
AFTER INSERT OR UPDATE OR DELETE ON employee
FOR EACH ROW EXECUTE FUNCTION fn_auto_audit();

CREATE TRIGGER trg_audit_project
AFTER INSERT OR UPDATE OR DELETE ON project
FOR EACH ROW EXECUTE FUNCTION fn_auto_audit();


-- ==============================================================================
-- 2. Procédure de Purge (Maintenance)
-- Pour éviter que la table de logs n'explose, on supprime les vieux logs.
-- ==============================================================================

CREATE OR REPLACE PROCEDURE sp_purge_logs(p_days_to_keep INT)
LANGUAGE plpgsql AS $$
DECLARE
    v_count INT;
BEGIN
    -- On compte d'abord pour le rapport
    SELECT COUNT(*) INTO v_count FROM audit_log 
    WHERE log_date < NOW() - (p_days_to_keep || ' days')::INTERVAL;

    -- On supprime
    DELETE FROM audit_log 
    WHERE log_date < NOW() - (p_days_to_keep || ' days')::INTERVAL;

    RAISE NOTICE 'Maintenance terminée : % logs supprimés (plus vieux que % jours).', v_count, p_days_to_keep;
END;
$$;

-- Exemple d'utilisation (à lancer chaque nuit par un cron) :
-- CALL sp_purge_logs(365); -- Garde 1 an d'historique


-- ==============================================================================
-- 3. Détection d'Anomalies (Forensic)
-- Une vue pour repérer les trucs bizarres (ex: salaires énormes ou factures suspectes)
-- ==============================================================================

CREATE OR REPLACE VIEW v_anomalies_alert AS
SELECT 
    'SALAIRE SUSPECT' as type_alerte,
    emp_id as ref_id,
    'Salaire > 10,000' as description
FROM employee 
WHERE current_salary > 10000

UNION ALL

SELECT 
    'FACTURE GEANTE' as type_alerte,
    invoice_id as ref_id,
    'Montant > 50,000' as description
FROM invoice 
WHERE total_amount > 50000;

-- Test rapide
SELECT * FROM v_anomalies_alert;