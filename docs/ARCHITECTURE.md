# Architecture — ANATECH DATABASE

> Statut : v0.9.0 (pré-version 1.0). Ce document décrit ce qui est **implémenté** ;
> les éléments non réalisés sont signalés explicitement (« non implémenté »).

## 1. Vue d'ensemble

```
┌──────────────────────────────────────────────────────────────────────┐
│ Applications intégratrices (ASKI, IMMO AFRICA, gestion, stock…)      │
│ ANATECH STUDIO (Flutter : Android, Windows, Linux)   CLI `anatech`   │
├──────────────────────────────────────────────────────────────────────┤
│ ANATECH SDK (packages/anatech_sdk)                                    │
│  API asynchrone typée · rôles/utilisateurs (RBAC) · licences          │
│  · isolates pour sauvegarde/vérification/restauration                │
├──────────────────────────────────────────────────────────────────────┤
│ ANATECH CORE (packages/anatech_core)                                  │
│  engine/   schéma dynamique, CRUD, requêtes, transactions, audit     │
│  container/ conteneur .afdb, manifeste, verrou                        │
│  media/    fichiers gérés (adressage par contenu SHA-256)             │
│  backup/   .afdbpack (ZIP ou coffre SQLite chiffré)                   │
│  io/       CSV, XLSX (lecture/écriture maison), JSON, import/export  │
│  sync/     journal de modifications, HLC, fusion, conflits, LAN      │
│  license/  licences Ed25519 hors ligne                                │
├──────────────────────────────────────────────────────────────────────┤
│ SQLite 3.54 via SQLite3 Multiple Ciphers 2.7 (package:sqlite3 3.9,   │
│ bibliothèque native compilée et embarquée par les build hooks Dart)  │
└──────────────────────────────────────────────────────────────────────┘
```

Aucun service cloud n'est requis. Le réseau n'est utilisé que si l'utilisateur
lance une synchronisation sur réseau local.

## 2. Monorepo

| Dossier | Rôle |
|---|---|
| `packages/anatech_core` | Moteur (Dart pur + SQLite natif). CLI `bin/anatech.dart`, émetteur de licences `tool/license_issuer.dart`, bancs d'essai `benchmark/`. |
| `packages/anatech_sdk` | API publique pour les applications. |
| `apps/anatech_studio` | Application graphique Flutter. |
| `examples` | Intégrations : boutique, immobilier, RH (exécutées par les tests). |
| `docs` | Documentation, ADR, rapports de phase. |
| `.github/workflows` | Intégration continue. |

Espace de travail *pub workspace* : une seule résolution de dépendances
(`pubspec.lock` racine). Le choix de la bibliothèque SQLite (`sqlite3mc`) est fait
une fois dans le `pubspec.yaml` racine (`hooks.user_defines`).

## 3. Décisions d'architecture (ADR)

| ADR | Décision |
|---|---|
| [0001](adr/0001-sqlite-as-storage.md) | SQLite comme moteur de stockage plutôt qu'un moteur écrit de zéro. |
| [0002](adr/0002-sqlite3mc-encryption.md) | Chiffrement par SQLite3 Multiple Ciphers (format SQLCipher v4). |
| [0003](adr/0003-dynamic-schema-no-orm.md) | Schéma dynamique catalogué, pas d'ORM généré (Drift non retenu). |
| [0004](adr/0004-encrypted-packs-sqlite-vault.md) | Archives chiffrées = coffre SQLite chiffré, pas d'AES en Dart pur. |
| [0005](adr/0005-inhouse-xlsx.md) | Lecture/écriture XLSX maison, interopérabilité vérifiée avec openpyxl. |
| [0006](adr/0006-sync-op-log-field-merge.md) | Synchronisation par journal d'opérations, HLC, fusion par champ. |
| [0007](adr/0007-native-zlib-zip-writer.md) | Écriture ZIP en streaming sur zlib natif (ZIP64). |
| [0008](adr/0008-offline-ed25519-licenses.md) | Licences signées Ed25519 vérifiées hors ligne. |

## 4. Flux principaux

**Écriture** : `AnatechDb.insert` → contrôle de permission (SDK) → `AnatechDatabase.insert`
→ validation/encodage par type (`ValueCodec`) → `INSERT` paramétré dans une transaction
`BEGIN IMMEDIATE` (ou un SAVEPOINT si imbriquée) → journal de modifications (si synchro
activée) et audit chaîné → `COMMIT` → invalidation du cache L1 → notification `changes`.

**Sauvegarde** : `VACUUM INTO` (instantané cohérent même base ouverte) → archive
`.afdbpack` (ZIP ou coffre chiffré) avec manifeste et SHA-256 de chaque entrée →
relecture et vérification → historique dans `_anatech_backups`.

**Restauration** : vérification complète de l'archive → extraction dans un dossier
temporaire → contrôles (chemins, empreintes, `integrity_check`, identité) → bascule
atomique ; une base existante n'est jamais écrasée sans être déplacée en
`.before-restore-<horodatage>`.

## 5. Concurrence et processus

* Un conteneur ouvert est verrouillé (verrou de fichier exclusif + registre en
  processus) : deux processus ne peuvent pas écrire la même base.
* Le moteur est synchrone (appels SQLite) ; le SDK expose des `Future`. Les
  opérations longues (sauvegarde, vérification, restauration) s'exécutent dans un
  isolate. **Limite connue** : l'import Excel/CSV s'exécute sur l'isolate appelant
  (Studio affiche une boîte de progression bloquante).
* WAL + `synchronous=FULL` : une transaction validée survit à une coupure de courant.

## 6. Portabilité

Le conteneur `.afdb` est un dossier autonome (base, manifeste, médias, sauvegardes).
Il se copie entre Android, Windows et Linux ; les chemins internes sont relatifs et
utilisent `/`.

## 7. Limites d'architecture connues (v0.9)

* Pas de relais de synchronisation distant (seulement fichiers et réseau local).
* Les modifications de schéma ne sont pas synchronisées : les appareils doivent avoir
  le même schéma, sinon l'import est refusé atomiquement.
* Les fichiers médias ne sont pas chiffrés (seule la base l'est).
* Pas de serveur d'activation de licence en ligne (vérification hors ligne seulement).
