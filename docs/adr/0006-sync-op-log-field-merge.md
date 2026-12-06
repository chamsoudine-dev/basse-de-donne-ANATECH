# ADR-0006 — Synchronisation par journal d'opérations et fusion par champ

**Statut** : accepté (phase 7).

**Décision** : chaque écriture (si la synchro est activée) produit une modification
(`change_id` unique, appareil, HLC, avant/après). Les paquets transportent les modifications
non acquittées par le pair. À l'application : idempotence par `change_id`, puis fusion
**par champ** selon la politique de la colonne/table :
`additive` (on applique le delta : stocks, compteurs), `lastWriterWins` (HLC), `manual`
(conflit enregistré, rien n'est écrasé). Jamais de « dernier écrit gagne » global.
Les suppressions face à des modifications, et les suppressions bloquées par RESTRICT,
deviennent des conflits explicites.

**Conséquences** : convergence vérifiée par tests (ex. stock 10 → A vend 2, B reçoit 5
→ 13 sur les deux appareils) ; le schéma n'est pas synchronisé (refus si différent) ;
pas de relais distant en v1.
