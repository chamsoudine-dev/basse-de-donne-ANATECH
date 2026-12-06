# Conception de la base de données

## 1. Conteneur `.afdb`

```
CLIENTS.afdb/
├── manifest.json      format, version, identifiant, nom, chiffrée (oui/non) — aucun secret
├── database.db        SQLite (WAL), éventuellement chiffrée
├── media/             fichiers gérés : media/<catégorie>/<aa>/<sha256>.<ext>
│   ├── images/ documents/ audio/ video/ attachments/
├── backups/           sauvegardes .afdbpack (copier aussi ailleurs !)
├── exports/  sync/  logs/  tmp/
```

* Création atomique : construction dans un dossier temporaire puis renommage.
* `manifest.json` : écrit de façon atomique (fichier temporaire + `rename`), les clés
  inconnues sont conservées (compatibilité ascendante) ; une version de format plus
  récente est refusée (`unsupportedVersion`).
* L'identifiant du conteneur est aussi stocké dans `_anatech_meta` : un manifeste
  qui ne correspond pas à la base est refusé.

## 2. Tables utilisateur

Chaque table créée par l'utilisateur est une table SQLite `STRICT` avec colonnes
système :

| Colonne | Type | Rôle |
|---|---|---|
| `_id` | TEXT PK | UUID v7 (ordonné dans le temps, généré hors ligne sans collision pratique) |
| `_version` | INTEGER | incrémenté à chaque modification (concurrence optimiste) |
| `_created_at`, `_updated_at` | TEXT | ISO 8601 UTC |
| `_hlc` | TEXT | horloge logique hybride de la dernière écriture (synchronisation) |

### Types

| Type ANATECH | Stockage SQLite | Remarques |
|---|---|---|
| text | TEXT | `maxLength`, `allowedValues` |
| integer | INTEGER | 64 bits |
| decimal | INTEGER mis à l'échelle | ex. `scale: 2` → 12,34 stocké 1234 ; aucun arrondi silencieux (refus si trop de décimales), restitué en chaîne exacte |
| boolean | INTEGER + CHECK (0,1) | |
| date / time / datetime | TEXT ISO 8601 | conversions Excel (numéros de série) gérées à l'import |
| json | TEXT | validé |
| blob | BLOB | |
| fileRef | TEXT → `_anatech_files(id)` | ON DELETE RESTRICT |
| uuid | TEXT | avec `references` = relation (clé étrangère) |

Relations : `ForeignKey(table, onDelete: restrict | cascade | setNull)` ; un index est
créé automatiquement sur chaque colonne de clé étrangère. Les liaisons
plusieurs-à-plusieurs passent par `createManyToMany`.

### Évolution du schéma

* `addColumn` simple → `ALTER TABLE ADD COLUMN`.
* Autres changements (type, contrainte, suppression) → reconstruction en 12 étapes
  recommandée par SQLite (nouvelle table, copie avec conversion validée, échange,
  index, `foreign_key_check`), dans une transaction, clés étrangères suspendues
  uniquement pendant l'opération.
* Les opérations destructives exigent `confirmDataLoss: true`.
* Une table référencée ne peut pas être supprimée.

## 3. Tables système (`_anatech_*`)

| Table | Rôle |
|---|---|
| `_anatech_meta` | clé/valeur : version du méta-schéma, id du conteneur, politiques |
| `_anatech_tables` | catalogue : définition JSON de chaque table |
| `_anatech_audit` | journal d'audit chaîné (`hash = SHA-256(prev_hash + contenu)`) |
| `_anatech_files`, `_anatech_file_links` | fichiers gérés et liens vers les enregistrements |
| `_anatech_changes` | journal de modifications pour la synchronisation (`change_id` unique) |
| `_anatech_sync_peers` | curseurs par appareil (envoyé/reçu) |
| `_anatech_conflicts` | conflits en attente/résolus |
| `_anatech_backups` | historique des sauvegardes |

Version du méta-schéma : 1. Une base créée par une version plus récente est refusée
plutôt qu'ouverte partiellement.

## 4. Requêtes

* Toujours paramétrées ; les identifiants (noms de tables/colonnes) sont validés
  (`^[A-Za-z][A-Za-z0-9_]{0,62}$`, préfixes réservés `_`, `sqlite_`, `anatech_`) puis
  cités.
* Filtres : `eq, ne, lt, lte, gt, gte, contains, startsWith, endsWith, inList, isNull, isNotNull`.
* Pagination : `limit/offset` (limité à 100 000) ou `scan()` par clé (*keyset*) pour
  les parcours complets.
* `selectSql` : une seule instruction en lecture seule (contrôlée par SQLite
  `stmt.isReadOnly`), réservée au rôle admin dans le SDK.

## 5. Cache L1

Cache LRU des enregistrements lus par `get` (capacité par défaut 2 000). Invalidé à
chaque écriture de l'enregistrement, à chaque changement de schéma de la table et
entièrement en cas d'annulation de transaction. Mesure : voir
[PERFORMANCE.md](PERFORMANCE.md).

## 6. Intégrité

`checkIntegrity()` : `PRAGMA integrity_check`, `foreign_key_check`, cohérence du
catalogue avec `PRAGMA table_info`, vérification de la chaîne d'audit. Les fichiers
médias se vérifient séparément (`files.verify()` : présence et SHA-256).
