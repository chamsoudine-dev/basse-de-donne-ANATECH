# Sécurité — ANATECH DATABASE

Aucun logiciel n'offre une sécurité absolue. Ce document décrit les protections
réellement implémentées, leurs limites et les risques résiduels. Le modèle de menaces
détaillé est dans [docs/THREAT_MODEL.md](docs/THREAT_MODEL.md).

## Signaler une vulnérabilité

Ne publiez pas de détails dans un ticket public. Écrivez à l'adresse de sécurité
d'AFRICA DIGITAL FACTORY (**à définir par l'éditeur — non fournie à ce jour**) avec une
description, les versions concernées et un moyen de reproduction. Objectif de réponse
proposé : accusé de réception sous 5 jours ouvrés.

## Protections implémentées

| Domaine | Mesure | Où |
|---|---|---|
| Chiffrement au repos | AES-256-CBC avec HMAC-SHA512 par page, dérivation PBKDF2-HMAC-SHA512 256 000 itérations (format SQLCipher v4, via SQLite3 Multiple Ciphers), clé fournie par l'utilisateur, vérifiée à l'ouverture (mauvaise clé → `wrongKey`, aucune donnée lue) | `engine/database.dart`, ADR-0002 |
| Changement de clé | copie `VACUUM INTO`, `PRAGMA rekey`, contrôle d'intégrité, puis échange : jamais de base à moitié rechiffrée | `container.changeEncryptionKey` |
| Sauvegardes chiffrées | coffre SQLite chiffré, clé dérivée du mot de passe | `backup/pack_io.dart`, ADR-0004 |
| Secrets | aucune clé dans le code ; clés mémorisées seulement à la demande, dans le stockage sécurisé du système (Android Keystore / Windows Credential Manager / libsecret) ; CLI : secrets par variables d'environnement ou fichiers, jamais en argument | `apps/anatech_studio/lib/state.dart`, `bin/anatech.dart` |
| Mots de passe des utilisateurs | PBKDF2-HMAC-SHA256, 150 000 itérations, sel aléatoire de 16 octets, comparaison en temps constant ; jamais stockés en clair | `anatech_sdk/lib/src/access.dart` |
| Contrôle d'accès | rôles (admin, editor, viewer, rôles personnalisés par table) vérifiés par le SDK avant chaque opération | SDK |
| Injection SQL | requêtes paramétrées ; identifiants validés puis cités ; `selectSql` limité à une instruction en lecture seule (vérifié par SQLite) | moteur |
| Fichiers importés | taille maximale, extensions exécutables bloquées, signature binaire contrôlée (exécutable déguisé refusé), chemins d'archive vérifiés (pas de `../`), formules CSV neutralisées à l'export | `media/`, `backup/`, `io/csv.dart` |
| Intégrité | `integrity_check`, `foreign_key_check`, SHA-256 de chaque fichier et entrée d'archive, journal d'audit chaîné par hachage | moteur, sauvegarde |
| Synchronisation LAN | échanges chiffrés avec le code d'appairage, 5 échecs maximum puis arrêt | `sync/lan.dart` |
| Licences | signature Ed25519 vérifiée hors ligne ; la clé privée n'est jamais dans le dépôt ni dans l'application ; l'outil refuse d'écrire une clé privée dans un dépôt git | `license/`, `tool/license_issuer.dart` |
| Dépôt | `.gitignore` exclut bases, sauvegardes, clés, keystores, `.env` | `.gitignore` |

## Limites connues (honnêtes)

* **Les fichiers médias ne sont pas chiffrés** dans le conteneur, même si la base l'est.
  Les sauvegardes avec mot de passe, elles, les chiffrent.
* **Clé perdue = données perdues.** Il n'existe aucune porte dérobée.
* Le contrôle d'accès par utilisateurs protège dans l'application ; quelqu'un qui copie
  le dossier d'une base non chiffrée peut la lire avec n'importe quel outil SQLite.
* Clés de base et mots de passe de sauvegarde passent par la dérivation du format
  SQLCipher v4 (PBKDF2-HMAC-SHA512, 256 000 itérations) : cela ralentit une attaque
  hors ligne mais un mot de passe faible reste devinable.
* La synchronisation LAN repose sur un code d'appairage à usage court : elle ne doit
  pas être exposée sur Internet.
* Pas encore d'audit de sécurité externe ni de test d'intrusion.
* Le fichier `-wal` de SQLite peut contenir des pages récentes ; il est chiffré lui aussi
  quand la base l'est.

## Bonnes pratiques recommandées aux utilisateurs

1. Chiffrer les bases contenant des données personnelles ou financières.
2. Conserver la clé hors de l'appareil (coffre de mots de passe, papier sous clé).
3. Faire des sauvegardes chiffrées et en garder une copie hors de l'appareil.
4. Activer le verrouillage de l'écran et le chiffrement du disque du système.
5. Créer des utilisateurs avec le rôle minimal nécessaire.
