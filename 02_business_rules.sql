/* PROJET ERP - SCRIPT 02 : REGLES METIER (BUSINESS LOGIC)
   Auteur : Anouer OUERGHI
   Description : Implémentation des triggers pour garantir l'intégrité des données.
   Ici, on empêche les erreurs humaines et les fraudes.
*/

-- ==============================================================================
-- REGLE 1 : Protection des Salaires
-- "Un salaire ne peut pas diminuer sans justification"
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_check_salary_decrease()
RETURNS TRIGGER AS $$
BEGIN
    -- On vérifie si le nouveau salaire est inférieur à l'ancien
    IF NEW.current_salary < OLD.current_salary THEN
        RAISE EXCEPTION 'INTERDIT : Le salaire ne peut pas être diminué (Ancien: %, Nouveau: %). Contactez les RH.', 
        OLD.current_salary, NEW.current_salary;
    END IF;
    
    -- Si le salaire augmente, on garde une trace dans l'historique (Bonus)
    IF NEW.current_salary > OLD.current_salary THEN
        INSERT INTO salary_history (emp_id, old_salary, new_salary, changed_by)
        VALUES (NEW.emp_id, OLD.current_salary, NEW.current_salary, current_user);
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_prevent_salary_drop
BEFORE UPDATE OF current_salary ON employee
FOR EACH ROW
EXECUTE FUNCTION fn_check_salary_decrease();


-- ==============================================================================
-- REGLE 2 : Immutabilité des Factures
-- "Une facture validée devient immuable (impossible de la modifier ou supprimer)"
-- ==============================================================================

CREATE OR REPLACE FUNCTION fn_freeze_validated_invoices()
RETURNS TRIGGER AS $$
BEGIN
    -- Si la facture est déjà validée ou payée...
    IF OLD.status IN ('VALIDATED', 'PAID') THEN
        -- ... on interdit toute modification sauf le passage de VALIDATED à PAID
        IF TG_OP = 'DELETE' THEN
            RAISE EXCEPTION 'SECUTITÉ : Impossible de supprimer une facture comptabilisée (ID: %).', OLD.invoice_id;
        ELSIF TG_OP = 'UPDATE' THEN
            -- On autorise uniquement le changement de statut vers 'PAID'
            IF NEW.status = 'PAID' AND OLD.status = 'VALIDATED' THEN
                RETURN NEW; -- C'est autorisé
            ELSE
                RAISE EXCEPTION 'SÉCURITÉ : Impossible de modifier une facture validée. Créez un avoir.';
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_freeze_invoice
BEFORE UPDATE OR DELETE ON invoice
FOR EACH ROW
EXECUTE FUNCTION fn_freeze_validated_invoices();


-- ==============================================================================
-- REGLE 3 : Cohérence des Factures (Validation différée)
-- "Une facture doit avoir au moins une ligne"
-- ==============================================================================

/*
   NOTE TECHNIQUE :
   C'est un "CONSTRAINT TRIGGER". Contrairement aux triggers normaux,
   celui-ci se déclenche à la fin de la transaction (COMMIT).
   Cela permet de créer la facture (Header) PUIS les lignes (Lines)
   sans que le système ne bloque immédiatement.
*/

CREATE OR REPLACE FUNCTION fn_check_invoice_has_lines()
RETURNS TRIGGER AS $$
BEGIN
    -- On compte les lignes pour cette facture
    IF NOT EXISTS (SELECT 1 FROM invoice_line WHERE invoice_id = NEW.invoice_id) THEN
        RAISE EXCEPTION 'ERREUR COMPTABLE : La facture % n''a aucune ligne. Impossible de l''enregistrer.', NEW.invoice_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE CONSTRAINT TRIGGER trg_invoice_must_have_lines
AFTER INSERT ON invoice
DEFERRABLE INITIALLY DEFERRED -- Le secret est ici : on vérifie à la fin !
FOR EACH ROW
EXECUTE FUNCTION fn_check_invoice_has_lines();

-- Fin du script 02