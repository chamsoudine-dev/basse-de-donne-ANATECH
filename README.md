# ANATECH DATABASE

**Moteur de données local, portable et sécurisé** pour Android et Windows, par
AFRICA DIGITAL FACTORY. Fonctionne **sans Internet** ; la synchronisation entre appareils
est optionnelle.

| Composant | Rôle | Dossier |
|---|---|---|
| **ANATECH CORE** | moteur : SQLite chiffrable, tables et relations dynamiques, transactions, contraintes, index, migrations, audit, conteneur `.afdb` | `packages/anatech_core` |
| **ANATECH SDK** | API Dart/Flutter typée et asynchrone, utilisateurs et rôles, licences | `packages/anatech_sdk` |
| **ANATECH STUDIO** | application Flutter FR/EN : bases, structure, données, fichiers, Excel, sauvegardes, synchro, sécurité | `apps/anatech_studio` |
| **ANATECH SYNC** | synchronisation par fichier ou réseau local, journal d'opérations, HLC, fusion par champ, conflits explicites | `packages/anatech_core/lib/src/sync` |

## État réel (v0.9.0, 6 décembre 2026)

* Tests automatisés : **105 tests passent** (87 moteur, 8 SDK, 3 exemples, 7 Studio),
  localement et sur GitHub Actions (Linux) ; moteur : 86 + 1 ignoré sous Windows.
* Compilé par la CI : **Android APK** ✔, **Windows x64** ✔ (tests du moteur aussi sous
  Windows), **Linux** ✔ — [run 47712484546](https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546) ; détails dans
  [docs/reports/FINAL_REPORT.md](docs/reports/FINAL_REPORT.md).
* **Jamais testé sur un téléphone ou un PC Windows réel.** Les binaires ne sont pas signés
  pour la distribution.
* Performances **mesurées** : [docs/PERFORMANCE.md](docs/PERFORMANCE.md).
* Limites connues : fichiers joints non chiffrés, pas de relais de synchro Internet, schéma
  non synchronisé, prix et documents juridiques à valider. Détails :
  [SECURITY.md](SECURITY.md), [docs/RISK_REGISTER.md](docs/RISK_REGISTER.md).

## Points forts

* Montants **exacts** (décimaux en entiers mis à l'échelle), tables `STRICT`, clés
  étrangères, verrou optimiste, journal d'audit chaîné.
* Chiffrement AES-256 (format SQLCipher v4 via SQLite3 Multiple Ciphers) ; clés jamais dans
  le code, mémorisées seulement dans le stockage sécurisé du système.
* Excel/CSV/JSON comme **format d'échange** : aperçu, choix de la feuille, correspondance
  des colonnes, types, doublons, simulation, transaction, rapport ligne par ligne.
* Sauvegardes `.afdbpack` vérifiées par SHA-256, chiffrables, restaurables ailleurs ; la
  restauration n'écrase jamais une base existante.
* Synchronisation sans « dernier écrit gagne » global : stocks additifs, conflits manuels
  pour l'argent, idempotence par identifiant d'opération.
* **L'expiration d'une licence ne bloque jamais l'accès, l'export ni la sauvegarde.**

## Démarrage rapide

```bash
flutter pub get
cd apps/anatech_studio && flutter run            # Studio
```

```dart
final anatech = await Anatech.initialize(AnatechConfig(dataDirectory: dir));
final db = await anatech.createDatabase('Boutique');
await db.createTable(TableDef('clients', columns: const [
  ColumnDef('nom', FieldType.text, required: true),
]));
await db.insert('clients', {'nom': 'Awa'});
```

## Documentation

| Utilisateurs | Développeurs | Projet |
|---|---|---|
| [Installation](docs/INSTALLATION.md) | [Guide du SDK](docs/SDK_GUIDE.md) | [Architecture](docs/ARCHITECTURE.md) |
| [Guide utilisateur](docs/USER_GUIDE.md) | [Référence API](docs/API_REFERENCE.md) | [Conception de la base](docs/DATABASE_DESIGN.md) |
| [Sauvegarde et restauration](docs/BACKUP_AND_RESTORE.md) | [Guide du développeur](docs/DEVELOPER_GUIDE.md) | [Décisions (ADR)](docs/adr/) |
| [Licences et éditions](docs/LICENSING.md) | [Synchronisation](docs/SYNC_ARCHITECTURE.md) | [Modèle de menaces](docs/THREAT_MODEL.md) |
| [Documents juridiques (brouillons)](docs/legal/) | [Contribuer](CONTRIBUTING.md) | [Registre des risques](docs/RISK_REGISTER.md) |
| [Sécurité](SECURITY.md) | [Performances](docs/PERFORMANCE.md) | [Rapports](docs/reports/) · [Changements](CHANGELOG.md) |

## Licence

Code source visible mais **tous droits réservés** à titre provisoire (décision de
l'éditeur en attente) : voir [LICENSE](LICENSE) et [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
