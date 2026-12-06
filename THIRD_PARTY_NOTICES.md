# Composants tiers

Versions verrouillées dans `pubspec.lock`. Les textes complets des licences sont fournis
avec chaque paquet (cache pub) et, pour Studio, affichés dans *Licence → Licences tierces*
(`showLicensePage` de Flutter).

| Composant | Version | Licence | Usage |
|---|---|---|---|
| SQLite | 3.54.1 | domaine public | moteur de stockage |
| SQLite3 Multiple Ciphers (Ulrich Telle) | 2.7.1 | MIT | chiffrement de la base et des coffres |
| sqlite3 (Simon Binder) | 3.9.3 | MIT | liaison Dart, compilation par build hooks |
| archive (Brendan Duncan) | 4.7.1 | MIT | lecture ZIP/XLSX, CRC-32 |
| xml (Lukas Renggli) | 7.2.0 | MIT | XLSX |
| cryptography (dint.dev) | 2.9.0 | Apache-2.0 | Ed25519, PBKDF2 |
| crypto, path, meta, collection, intl | — | BSD-3-Clause (Dart project authors) | utilitaires |
| uuid (Yulian Kuncheff) | 4.6.0 | MIT | identifiants |
| Flutter, material_ui, flutter_localizations, path_provider | 3.50.2 / 1.12.0 / — / 2.1.6 | BSD-3-Clause (Flutter Authors) | Studio |
| file_picker (Miguel Ruivo) | 13.5.0 | MIT | Studio |
| flutter_secure_storage (German Saprykin) | 11.2.0 | BSD-3-Clause | Studio, stockage sécurisé des clés |

Outils de test seulement (non distribués) : `test`, `lints`, `flutter_lints`, Python
`openpyxl` 3.1.5 (MIT).

Les dépendances transitives sont listées par `flutter pub deps`. Avant une distribution
commerciale, faire générer et vérifier la liste complète (la CI produit un rapport de
dépendances et d'avis de sécurité OSV).
