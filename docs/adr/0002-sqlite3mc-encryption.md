# ADR-0002 — Chiffrement par SQLite3 Multiple Ciphers

**Statut** : accepté (phase 5).

**Contexte** : chiffrement au repos optionnel, sans dépendance cloud, sur Android et Windows.

**Options** : SQLCipher (bibliothèque séparée, intégration Flutter plus lourde), SEE
(licence commerciale 2 000 USD, code source à compiler), chiffrement applicatif champ par
champ (fuite des métadonnées, requêtes impossibles), SQLite3 Multiple Ciphers (MIT).

**Décision** : SQLite3 Multiple Ciphers 2.7, sélectionné par `hooks.user_defines.sqlite3.source:
sqlite3mc` du paquet `sqlite3` 3.9 (compilé par les build hooks, aucune bibliothèque système
requise), en mode compatible SQLCipher v4 (`cipher='sqlcipher'; legacy=4`).

**Constats expérimentaux** : l'API de sauvegarde SQLite ne copie pas d'une base chiffrée vers
une base en clair ; `VACUUM INTO` conserve la clé de la source ; `PRAGMA rekey` fonctionne sur
une base hors WAL. D'où la procédure de changement de clé : `VACUUM INTO` → `rekey` →
`integrity_check` → échange atomique.

**Conséquences** : bases lisibles par les outils SQLCipher v4 avec la clé ; mauvaise clé
détectée à l'ouverture (`SqliteException 26` → `wrongKey`).
