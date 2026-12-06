# Rapports de phase

Chaque phase est rattachée à son commit (vérifiable avec `git show <commit>`). Les
résultats de tests indiqués ont été **exécutés** ; les limites sont reprises dans le
rapport final.

| Phase | Commit | Livré | Vérification | Décisions / problèmes |
|---|---|---|---|---|
| 0 — Cadrage, espace de travail | `644e1e8` | monorepo pub workspace, `.gitignore` (bases, sauvegardes, clés, `.env`) | `dart analyze` | Flutter 3.50.2 / Dart 3.14.2 ; SQLite comme moteur ([ADR-0001](../adr/0001-sqlite-as-storage.md)) |
| 1 — ANATECH CORE | `644e1e8` | schéma dynamique catalogué, 11 types, décimaux exacts, relations, index, contraintes, transactions, verrou optimiste, cache L1, audit chaîné, intégrité, migrations | tests moteur | schéma dynamique sans ORM ([ADR-0003](../adr/0003-dynamic-schema-no-orm.md)) |
| 2 — Conteneur `.afdb` | `644e1e8` | manifeste versionné, verrou exclusif, médias dédupliqués, copie/déplacement/suppression confirmée | tests de création interrompue, manifeste/base corrompus | |
| 3 — Excel Bridge | `3912e02` | CSV RFC 4180, XLSX en flux maison, JSON ; import (aperçu, mapping, types, doublons, simulation, rapport) et export | interopérabilité openpyxl, 20 000 lignes | XLSX maison ([ADR-0005](../adr/0005-inhouse-xlsx.md)) |
| 5 — Sécurité | `644e1e8`, `680d860` | chiffrement SQLCipher v4 via sqlite3mc, changement de clé sans perte, PBKDF2 utilisateurs, rôles, politique de fichiers | mauvaise clé, rechiffrement, exécutables déguisés | [ADR-0002](../adr/0002-sqlite3mc-encryption.md) |
| 6 — Sauvegarde | `c3ec6ca` | `.afdbpack` ZIP ou coffre chiffré, vérification SHA-256, restauration sûre, politique automatique | paquet altéré, écritures concurrentes, base existante préservée | coffre SQLite ([ADR-0004](../adr/0004-encrypted-packs-sqlite-vault.md)) |
| 7 — ANATECH SYNC | `030f27b`, `3c3872a` | journal d'opérations, HLC, fusion par champ, conflits explicites, `.afsync`, LAN chiffré | 2 et 3 appareils, idempotence, LAN réel | [ADR-0006](../adr/0006-sync-op-log-field-merge.md) ; pas de relais Internet |
| 8 — SDK et exemples | `680d860`, `10426d8` | API asynchrone, isolates, sessions, licences ; exemples boutique, immobilier, RH | 8 + 3 tests | **défaut trouvé** : texte obligatoire vide accepté → corrigé |
| 9 — STUDIO, CLI, banc d'essai, CI | `663d244` | Studio Flutter FR/EN (12 écrans), CLI `anatech`, outil de licences, banc d'essai, workflow CI | 7 tests Studio ; banc 100 000 lignes | **défauts trouvés** par les mesures : export XLSX lent, CSV à mémoire non bornée → corrigés ([ADR-0007](../adr/0007-native-zlib-zip-writer.md)) ; délégués Cupertino manquants en français |
| 10 — Licences | `3c3872a`, `663d244` | Ed25519 hors ligne, éditions, outil d'émission | licence falsifiée, expirée, liée à un appareil | [ADR-0008](../adr/0008-offline-ed25519-licenses.md) ; prix = décision commerciale |
| 11 — CI, documentation, durcissement | `5dd0278` → `6ea13cf` | documentation complète, ADR, brouillons juridiques ; correctifs CI | CI Linux verte ; Windows : 4 échecs révélés puis corrigés | **défauts trouvés** : chiffrement possible sans bibliothèque de chiffrement (refusé désormais) ; ordre d'insertion non garanti dans une même milliseconde (identifiants monotones) |

(La phase 4 du plan initial — interface — a été réalisée dans la phase 9.)
