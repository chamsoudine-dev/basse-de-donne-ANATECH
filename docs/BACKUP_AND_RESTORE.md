# Sauvegarde et restauration

Code : `packages/anatech_core/lib/src/backup/`. Mesures : [PERFORMANCE.md](PERFORMANCE.md).

## Principe : la propriété des données d'abord

La sauvegarde, la vérification, la restauration et l'export **ne dépendent jamais de la
licence** (testé : `license_test.dart`). Seule la sauvegarde *automatique planifiée* est une
fonction des éditions Developer et Business.

## Format `.afdbpack`

Une archive contenant :

| Entrée | Contenu |
|---|---|
| `pack.json` | version du format, nom et identifiant du conteneur, date, appareil, note, nombre de lignes, liste de toutes les entrées avec taille et **SHA-256** |
| `container.json` | manifeste du conteneur |
| `database.db` | instantané cohérent de la base |
| `media/…` | fichiers joints (optionnel) |

Deux variantes, détectées par la signature du fichier :

* **ZIP** (sans mot de passe) : ZIP64, compression deflate, ouvrable par tout outil ZIP.
* **Coffre chiffré** (avec mot de passe) : fichier SQLite chiffré (SQLCipher v4 : AES-256,
  HMAC-SHA512, PBKDF2-SHA512 256 000 itérations), entrées découpées en blocs de 1 Mo
  ([ADR-0004](adr/0004-encrypted-packs-sqlite-vault.md)). Le mot de passe de la sauvegarde
  est **indépendant** de la clé de la base.

## Création

1. Instantané par `VACUUM INTO` : cohérent même pendant l'utilisation, prend en compte le
   WAL, conserve le chiffrement de la base. Le fichier actif n'est jamais copié « à chaud ».
2. Écriture de l'archive dans un fichier temporaire, en calculant les SHA-256 en une passe.
3. **Vérification** : relecture de chaque entrée et comparaison des empreintes (option
   `verify`, activée par défaut).
4. Déplacement atomique vers la destination, inscription dans l'historique.

Dans Studio et le SDK (`createBackupAsync`), la compression, le chiffrement et la vérification
se font dans un isolate séparé ; seule l'étape 1 bloque brièvement.

## Restauration

`BackupEngine.restore(pack, cible, password:, encryptionKey:, replaceExisting:)` :

1. Vérification de chaque SHA-256 pendant l'extraction dans un dossier de travail.
2. Contrôle des versions de format (une sauvegarde plus récente que le moteur est refusée :
   `unsupportedVersion`).
3. Ouverture de la base restaurée (avec sa clé si elle est chiffrée) et `integrity_check`.
4. Mise en place. **Une base existante n'est jamais supprimée** : avec `replaceExisting`, elle
   est renommée `<nom>.before-restore-<date>`.

Chemins d'archive contrôlés (pas de `../`, pas de chemin absolu) ; une archive altérée est
refusée (`corrupted`) avant toute écriture dans la cible.

## Sauvegarde automatique (Developer, Business)

`BackupPolicy(enabled, intervalHours = 24, keep = 7, directory, includeMedia)`. Studio
vérifie toutes les 15 minutes si une sauvegarde est due ; seules les sauvegardes
automatiques au-delà de `keep` sont supprimées, jamais les manuelles.

## Recommandations

* Garder au moins une copie **hors de l'appareil** (clé USB, autre PC) : Studio propose
  « Enregistrer une copie » ; sur Android, désinstaller l'application efface son dossier.
* Protéger par mot de passe toute sauvegarde qui quitte l'appareil.
* Tester une restauration de temps en temps (Studio : « Restaurer comme nouvelle base »).

## Ligne de commande

```bash
anatech backup ma_base.afdb /media/usb/
anatech verify-backup /media/usb/ma_base-2026-12-06.afdbpack
anatech restore /media/usb/ma_base-2026-12-06.afdbpack ./restauree.afdb
```

Mot de passe : variable `ANATECH_BACKUP_PASSWORD` ou `--password-file`.

## Tests (exécutés)

`backup_test.dart` : sauvegarde → vérification → restauration ailleurs ; sauvegarde prise
pendant des écritures (cohérence WAL) ; paquet à mot de passe illisible sans lui et refusé
avec un mauvais ; base chiffrée qui exige sa clé à la restauration ; **paquet altéré détecté
et restauration refusée** ; restauration par-dessus une base existante (l'ancienne est
conservée) ; sauvegarde sans médias ; politique automatique et rétention ; sauvegarde en
isolate. `zip_test.dart` : relecture ZIP/ZIP64 par trois implémentations, 70 000 entrées.
`container_test.dart` : création interrompue, fichier de base endommagé détecté.

Non testé à ce jour : coupure de courant réelle pendant l'écriture d'une sauvegarde
(l'écriture dans un fichier temporaire puis le renommage atomique sont la protection prévue).
