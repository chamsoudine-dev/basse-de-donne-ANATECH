# Guide du développeur

## Structure du dépôt

```
packages/anatech_core   moteur : SQLite chiffré, schéma, conteneur, import/export,
                        sauvegarde, synchro, fichiers, licences ; CLI (bin/), banc d'essai
packages/anatech_sdk    API publique asynchrone, accès/rôles, licences, bases récentes
examples/               boutique, immobilier, RH (+ tests, démo)
apps/anatech_studio     application Flutter (Android, Windows, Linux)
tool/license_issuer.dart  émission des licences (éditeur, hors ligne)
docs/                   documentation, ADR, rapports
```

Espace de travail pub (`pubspec.yaml` racine, `workspace:`), Flutter **3.50.2** /
Dart 3.14.2. Le `hooks.user_defines.sqlite3.source: sqlite3mc` de la racine sélectionne
SQLite3 Multiple Ciphers.

## Commandes

```bash
flutter pub get                                       # à la racine
dart format --line-length 100 packages examples      # (page_width 100 dans analysis_options)
dart analyze --fatal-infos packages/anatech_core packages/anatech_sdk examples
(cd apps/anatech_studio && flutter analyze)
(cd packages/anatech_core && dart test)               # 85 tests
(cd packages/anatech_sdk && dart test)                # 8 tests
(cd examples && dart test)                            # 3 tests
(cd apps/anatech_studio && flutter test)              # 7 tests
(cd packages/anatech_core && dart run benchmark/benchmark.dart --rows 100000)
```

Les tests d'interopérabilité XLSX utilisent Python 3 + `openpyxl` (ignorés s'ils sont
absents ; la CI les installe).

## Règles du projet

* **Intégrité d'abord** : toute écriture passe par une transaction ; aucune écriture de
  fichier sans fichier temporaire + renommage ; aucune suppression de données sans
  confirmation explicite.
* Requêtes **paramétrées** uniquement ; tout identifiant validé (`identifiers.dart`) puis cité.
* Aucune clé, aucun mot de passe, aucune base réelle dans le dépôt (`.gitignore`).
* Toute nouvelle fonction a ses tests, y compris des cas d'échec (fichier corrompu,
  interruption, mauvaise clé).
* Ne jamais désactiver un test pour faire passer la CI.
* Les fonctions de licence ne doivent **jamais** bloquer lecture, export, sauvegarde ou
  restauration.
* Textes de Studio : `apps/anatech_studio/lib/l10n/app_fr.arb` et `app_en.arb`
  (mêmes clés), puis `flutter gen-l10n` ; les fichiers générés sont versionnés.
* Studio importe `package:material_ui/material_ui.dart` (le chemin
  `package:flutter/material.dart` est déprécié depuis Flutter 3.50).

## Architecture

Voir [ARCHITECTURE.md](ARCHITECTURE.md), [DATABASE_DESIGN.md](DATABASE_DESIGN.md) et les
décisions dans [adr/](adr/).

## Ajouter une migration du format

1. Incrémenter la version du méta-schéma (`engine/meta_schema.dart`) et ajouter l'étape.
2. Les migrations s'exécutent dans une transaction à l'ouverture ; une base plus récente que
   le moteur est refusée (`unsupportedVersion`).
3. Tester l'ouverture d'une base de la version précédente.

## Publier une version

1. Mettre à jour `CHANGELOG.md` et les versions des `pubspec.yaml`.
2. Taguer `vX.Y.Z` et pousser le tag : la CI construit les binaires.
3. Créer la *release* GitHub avec les artefacts (action manuelle de l'éditeur).
4. Pour la distribution : keystore Android et certificat Windows de l'éditeur, clé
   publique de licence dans la variable de dépôt `ANATECH_LICENSE_PUBLIC_KEY`.
