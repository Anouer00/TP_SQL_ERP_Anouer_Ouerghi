/* PROJET ERP - SCRIPT 04 : TRANSACTIONS & CONCURRENCE
   Auteur : Anouer OUERGHI
   Description : Gestion des accès concurrents.
   On simule un scénario critique (validation de facture) et on prévient les blocages.
*/

-- ==============================================================================
-- 0. Nettoyage préalable (Pour éviter les doublons si on relance le script)
-- ==============================================================================
DELETE FROM invoice_line WHERE invoice_id IN (SELECT invoice_id FROM invoice WHERE status = 'DRAFT');
DELETE FROM invoice WHERE status = 'DRAFT';

-- ==============================================================================
-- 1. Préparation du terrain (Données de test)
-- ==============================================================================
-- On crée 3 factures brouillon
INSERT INTO invoice (client_name, total_amount, status) VALUES 
('Client A - Urgent', 500.00, 'DRAFT'),
('Client B - Normal', 1200.00, 'DRAFT'),
('Client C - VIP', 9999.00, 'DRAFT');

-- AJOUT DES LIGNES POUR TOUT LE MONDE (Correction ici !)
-- Sans ça, le trigger de la Partie 2 bloque la validation.

INSERT INTO invoice_line (invoice_id, description, quantity, unit_price) 
SELECT invoice_id, 'Service IT Urgent', 1, 500 
FROM invoice WHERE client_name = 'Client A - Urgent';

INSERT INTO invoice_line (invoice_id, description, quantity, unit_price) 
SELECT invoice_id, 'Maintenance Mensuelle', 2, 600 
FROM invoice WHERE client_name = 'Client B - Normal';

INSERT INTO invoice_line (invoice_id, description, quantity, unit_price) 
SELECT invoice_id, 'Installation Serveur', 1, 9999 
FROM invoice WHERE client_name = 'Client C - VIP';


-- ==============================================================================
-- 2. La Transaction Critique (Validation Robuste)
-- SCENARIO : Un comptable valide la facture A.
-- ==============================================================================

DO $$
DECLARE
    v_invoice_id INT;
BEGIN
    -- On cible la facture du Client A
    SELECT invoice_id INTO v_invoice_id FROM invoice WHERE client_name = 'Client A - Urgent';

    -- VERROUILLAGE EXPLICITE (Pessimistic Locking)
    PERFORM * FROM invoice WHERE invoice_id = v_invoice_id FOR UPDATE;

    -- Simulation de traitement
    PERFORM pg_sleep(1); 

    -- Validation
    UPDATE invoice SET status = 'VALIDATED' WHERE invoice_id = v_invoice_id;

    -- Audit
    INSERT INTO audit_log (table_name, operation, record_id, user_name, new_value)
    VALUES ('invoice', 'UPDATE', v_invoice_id, 'erp_admin', 'Status changed to VALIDATED');
END $$;


-- ==============================================================================
-- 3. Prévention des Deadlocks & "SKIP LOCKED"
-- SCENARIO : Un batch traite les restants (B et C).
-- ==============================================================================

DO $$
DECLARE
    r RECORD;
BEGIN
    RAISE NOTICE 'Démarrage du traitement par lots (Batch)...';

    -- On boucle sur les factures DRAFT restantes
    FOR r IN 
        SELECT * FROM invoice 
        WHERE status = 'DRAFT' 
        FOR UPDATE SKIP LOCKED 
    LOOP
        -- Maintenant ça va marcher car B et C ont des lignes !
        UPDATE invoice 
        SET status = 'VALIDATED' 
        WHERE invoice_id = r.invoice_id;
        
        RAISE NOTICE 'Facture % (%) validée automatiquement.', r.invoice_id, r.client_name;
    END LOOP;

    RAISE NOTICE 'Traitement terminé.';
END $$;

-- Fin du script 04