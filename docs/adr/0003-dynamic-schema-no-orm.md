# ADR-0003 — Schéma dynamique catalogué, sans ORM généré

**Statut** : accepté (phase 1).

**Contexte** : Studio permet à l'utilisateur de créer tables et colonnes à l'exécution ;
les applications intégratrices définissent aussi leur schéma par code.

**Décision** : catalogue `_anatech_tables` (définitions JSON), tables `STRICT`, SQL généré
et paramétré par le moteur. Drift (ou tout ORM à génération de code) n'est pas retenu : il
suppose un schéma connu à la compilation.

**Conséquences** : un seul moteur pour Studio et le SDK ; la validation des types est faite
par ANATECH (décimaux exacts, dates ISO) ; les applications perdent le typage statique des
lignes (accès `record['colonne']`).
