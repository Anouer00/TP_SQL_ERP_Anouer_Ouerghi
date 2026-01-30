PROJET ERP - ARCHITECTURE BASE DE DONNEES POSTGRESQL

Auteur : Anouer OUERGHI

1. CONTEXTE DU PROJET
Ce projet consiste en la conception et l'implémentation "From Scratch" d'une
base de données pour un ERP interne. L'objectif était de garantir l'intégrité
des données financières (factures, salaires) tout en gérant la sécurité et 
les accès concurrents de manière robuste.

2. ARCHITECTURE DES SCRIPTS (A exécuter dans l'ordre)
   
La solution est découpée en 5 scripts séquentiels :

- 01_schema.sql : 
  Création des tables avec typage fort (ENUM pour les statuts, NUMERIC pour 
  les montants). Utilisation de contraintes CHECK strictes (ex: budget > 0).

- 02_business_rules.sql : 
  Implémentation de la logique métier via des Triggers. Empêche la baisse
  injustifiée des salaires et garantit l'intégrité des factures.

- 03_security.sql : 
  Mise en place des rôles (Admin, RH, App, ReadOnly).
  Création de vues sécurisées pour masquer les salaires aux stagiaires.

- 04_transactions.sql : 
  Gestion de la concurrence et démonstration anti-deadlock.

- 05_maintenance.sql : 
  Système d'audit automatique et procédures de purge des logs.

3. CHOIX TECHNIQUES JUSTIFIES

A. Intégrité des Factures (Trigger DEFERRABLE)
Pour empêcher la création de factures "vides" (sans lignes), j'ai utilisé un 
Constraint Trigger configuré en "INITIALLY DEFERRED". Cela permet d'insérer 
l'en-tête, puis les lignes, et de ne vérifier la validité qu'au moment du 
COMMIT final. Une contrainte classique aurait bloqué l'insertion immédiate.

B. Gestion des Conflits (SKIP LOCKED)
Dans le scénario de validation en masse (batch) du script 04, j'ai utilisé 
la clause "FOR UPDATE SKIP LOCKED". Cela permet au processus de traiter 
toutes les factures libres et d'ignorer celles qui sont en cours de 
modification par un comptable, évitant ainsi les files d'attente et les deadlocks.

C. Sécurité et Privacy (Least Privilege)
J'ai appliqué le principe de moindre privilège. Le rôle 'erp_readonly' ne 
peut pas lire la table 'employee' directement. Il passe par une vue 
'v_employee_public' qui exclut volontairement la colonne 'current_salary'.

4. LIVRABLES SUPPLEMENTAIRES
   
Une image du diagramme relationnel (ERD.png) est fournie dans le dépôt pour 


visualiser les relations entre les 8 tables du projet.
