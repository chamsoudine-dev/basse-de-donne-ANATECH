# Installation

## 1. Binaires produits par la CI

Chaque push sur une branche `claude/**`, `main` ou un tag `v*` lance
`.github/workflows/ci.yml`, qui publie en **artefacts** (onglet *Actions* du dépôt, run
concerné, section *Artifacts* ; connexion GitHub requise, conservation 90 jours par défaut) :

| Artefact | Contenu |
|---|---|
| `anatech-studio-android` | `app-release.apk` |
| `anatech-studio-windows` | `anatech-studio-windows-x64.zip` |
| `anatech-studio-linux` | `anatech-studio-linux-x64.tar.gz` |
| `benchmark-results` | mesures du banc d'essai (50 000 lignes) |
| `dependency-report` | `pub outdated` + analyse OSV |

> **État :** ces binaires sont **compilés** par la CI mais **n'ont pas été testés sur un
> téléphone ou un PC réel** à ce jour. Ils ne sont pas signés pour la distribution
> (voir ci-dessous). Ne les utilisez pas en production sans essai préalable.

### Android

1. Copier `app-release.apk` sur le téléphone.
2. Autoriser l'installation d'applications de source inconnue pour le gestionnaire de
   fichiers utilisé, puis ouvrir l'APK.
3. Version minimale : celle de Flutter 3.50 (`flutter.minSdkVersion`).

Les bases sont dans le dossier privé de l'application : **la désinstallation les efface**.
Faites des sauvegardes et « Enregistrer une copie » vers la mémoire partagée ou une carte SD.

**Signature** : sans fichier `android/key.properties`, l'APK est signé avec la clé de
débogage (non publiable sur un store, et une mise à jour signée autrement exigera une
désinstallation). Pour une distribution, l'éditeur crée son keystore **hors du dépôt** :

```bash
keytool -genkey -v -keystore ~/anatech-release.jks -keyalg RSA -keysize 4096 -validity 10000 -alias anatech
```

puis `apps/anatech_studio/android/key.properties` (jamais versionné) :

```
storeFile=/chemin/absolu/anatech-release.jks
storePassword=…
keyAlias=anatech
keyPassword=…
```

En CI, ces valeurs doivent venir des *secrets* GitHub (non configurés à ce jour).

### Windows (10/11, x64)

1. Extraire `anatech-studio-windows-x64.zip` dans un dossier (ex. `C:\Programmes\ANATECH`).
2. Lancer `anatech_studio.exe`.
3. Si Windows signale l'absence de `MSVCP140.dll` ou `VCRUNTIME140.dll`, installer le
   *Microsoft Visual C++ Redistributable* x64 (prérequis habituel des applications Flutter
   Windows).

L'exécutable n'est pas signé (Authenticode) : SmartScreen peut avertir. Signature de code
= décision et certificat de l'éditeur.

Les données de l'application sont dans `%APPDATA%\AFRICA DIGITAL FACTORY\ANATECH Studio`
(dossier de support de l'application) ; les bases sont créées dans le dossier choisi
(par défaut `…\databases`).

### Linux (x64)

```bash
mkdir anatech && tar -xzf anatech-studio-linux-x64.tar.gz -C anatech && ./anatech/anatech_studio
```

Dépendances : GTK 3 et libsecret (stockage sécurisé des clés).

## 2. Compiler depuis les sources

Prérequis : Flutter **3.50.2** (Dart 3.14.2), un compilateur C (les build hooks compilent
SQLite3 Multiple Ciphers), Python 3 + `openpyxl` seulement pour certains tests.

```bash
git clone https://github.com/chamsoudine-dev/basse-de-donne-ANATECH.git
cd basse-de-donne-ANATECH
flutter pub get
```

```bash
cd apps/anatech_studio
flutter build apk --release --dart-define=ANATECH_LICENSE_PUBLIC_KEY=<clé publique base64>
```

```bash
flutter build windows --release --dart-define=ANATECH_LICENSE_PUBLIC_KEY=<clé publique base64>
```

Sans `ANATECH_LICENSE_PUBLIC_KEY`, Studio fonctionne en édition Community et ne peut pas
vérifier de licence. La clé publique n'est pas un secret ; la clé **privée** ne doit jamais
entrer dans le dépôt (voir [LICENSING.md](LICENSING.md)). En CI, elle vient de la variable
de dépôt `ANATECH_LICENSE_PUBLIC_KEY` (non définie à ce jour).

Windows exige Visual Studio 2022 avec la charge « Développement Desktop en C++ » ;
Android exige le SDK Android et Java 17.

## Outil en ligne de commande

`dart compile exe` n'embarque pas la bibliothèque SQLite compilée par les hooks : utiliser
`dart build cli`.

```bash
cd packages/anatech_core
dart build cli -t bin/anatech.dart -o ../../build/cli
../../build/cli/bundle/bin/anatech info ~/bases/Boutique.afdb
```

Le dossier `bundle/` (avec `lib/`) doit être copié entier. Commandes :

```
anatech info <db.afdb>
anatech check <db.afdb>                        # code de sortie 1 si problème
anatech backup <db.afdb> <dossier> [--no-media]
anatech verify-backup <pack.afdbpack>
anatech restore <pack.afdbpack> <cible.afdb>
anatech export <db.afdb> <table|--all> <fichier.csv|.xlsx|.json>
anatech import <db.afdb> <fichier> <table>
anatech sql <db.afdb> "SELECT …"               # lecture seule, sortie JSON
```

Clé de base : variable `ANATECH_KEY` ou `--key-file` ; mot de passe de sauvegarde :
`ANATECH_BACKUP_PASSWORD` ou `--password-file`. Jamais en argument (historique du shell).

## 3. Vérifier une installation de développement

```bash
cd packages/anatech_core && dart test
cd ../anatech_sdk && dart test
cd ../../examples && dart test
cd ../apps/anatech_studio && flutter test
```
