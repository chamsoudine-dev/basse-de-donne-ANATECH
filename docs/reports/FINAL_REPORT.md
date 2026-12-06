# Rapport final — ANATECH DATABASE v0.9.0

Date : 6 décembre 2026. Branche : `claude/wizardly-knuth-a0aidk`.
Dépôt : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH (le nom demandé,
« anatech-database », n'a pas été créé : le travail est dans le dépôt existant ;
renommer le dépôt est une action de l'éditeur).

## 1. Avancement réel

**Estimation : ≈ 85 % de la v1.0.** Tout le périmètre logiciel est implémenté et testé
automatiquement ; il manque ce qui exige des appareils réels, des décisions de l'éditeur
ou des services externes.

| Critère de validation v1.0 | État |
|---|---|
| CORE : bases, tables, relations, CRUD, transactions, index, contraintes, requêtes, migrations, intégrité | ✔ fait, testé |
| Conteneurs `.afdb` et `.afdbpack` | ✔ fait, testé |
| Excel/CSV/JSON comme format d'échange, import guidé | ✔ fait, testé (interop. openpyxl) |
| Chiffrement, stockage sécurisé des clés, RBAC, audit | ✔ fait, testé (stockage sécurisé : testé sans plateforme seulement) |
| Sauvegarde vérifiée, chiffrée, restauration ailleurs | ✔ fait, testé |
| SYNC fichier + LAN, HLC, idempotence, conflits explicites | ✔ fait, testé ; **relais distant non fait** |
| SDK typé asynchrone, erreurs normalisées, 3 exemples, guide | ✔ fait, testé |
| STUDIO Android + Windows, FR/EN, 12 écrans | ✔ fait ; tests widget ; **jamais lancé sur appareil réel** |
| Performances mesurées et documentées | ✔ conteneur Linux + runner CI ; **pas sur téléphone/PC Windows** |
| Licences Community/Developer/Business, expiration non bloquante | ✔ fait, testé ; prix = proposition |
| Modèle de menaces, registre des risques | ✔ |
| CI : format, analyse, tests, builds Android/Windows, dépendances, artefacts | ✔ run 47712484546 vert |
| Documentation obligatoire | ✔ (16 documents + ADR + juridique) |
| Release publique | ✘ non créée (action externe non autorisée explicitement) |

## 2. Tests (exécutés)

| Suite | Local (Linux) | CI Linux | CI Windows |
|---|---|---|---|
| anatech_core | 87 / 87 | 87 / 87 | 86 / 87 (1 ignoré : openpyxl absent du runner Windows) |
| anatech_sdk | 8 / 8 | 8 / 8 | non exécuté |
| examples | 3 / 3 | 3 / 3 | non exécuté |
| Studio (widget) | 7 / 7 | 7 / 7 | non exécuté |

Run de référence : [47712484546](https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546) (commit `e4c04b5`), entièrement vert.
Les runs précédents ont révélé sous Windows 4 échecs, tous corrigés (ordre d'insertion
dans une même milliseconde ; fichiers laissés ouverts dans les tests et la CLI ; fins de
ligne CRLF).

Aucun test désactivé. Scénarios d'échec couverts : coupure pendant la création, base et
manifeste corrompus, archive altérée, mauvaise clé, mauvais mot de passe, fichier exécutable
déguisé, import invalide (annulation totale), conflits de synchro, licence falsifiée ou
expirée, verrou concurrent.

## 3. Plateformes réellement compilées (CI GitHub Actions)

| Plateforme | Résultat CI | Artefact | Essai sur appareil réel |
|---|---|---|---|
| Android (APK release, arm/arm64/x64) | ✔ compilé | `anatech-studio-android` (31,3 Mo) | **non** |
| Windows x64 | ✔ compilé + tests du moteur | `anatech-studio-windows` (15,0 Mo) | **non** |
| Linux x64 | ✔ compilé + tous les tests | `anatech-studio-linux` (12,6 Mo) | non |
| iOS / macOS | non visé | — | — |

L'APK est signé avec la clé de débogage (aucun keystore de l'éditeur configuré) ; l'exécutable
Windows n'est pas signé. Analyse des dépendances : 111 paquets, aucune vulnérabilité connue
(OSV), dépendances directes à jour.

## 4. Performances mesurées

Voir [PERFORMANCE.md](../PERFORMANCE.md). Extraits (100 000 lignes, conteneur Linux 4 vCPU) :
insertion 15 143 lignes/s (une transaction), 3 479/s (une transaction par ligne) ;
lecture par id 56 576/s ; parcours 66 184 lignes/s ; export XLSX 19 309 lignes/s ;
import XLSX 9 534 lignes/s ; sauvegarde vérifiée de 80 Mo en 4,5 s ; synchro 18 508
modifications/s. **Aucune mesure sur téléphone ni PC Windows.**

## 5. Défauts trouvés et corrigés pendant le projet

1. Texte obligatoire accepté vide (exemple RH).
2. Export XLSX 10× trop lent, export CSV à mémoire non bornée (banc d'essai).
3. Délégués de localisation manquants en français (test Studio).
4. Clé de chiffrement acceptée par un SQLite sans chiffrement → données en clair possibles
   (relecture doc/code) : désormais refusé.
5. Ordre d'insertion non garanti dans une même milliseconde (CI Windows) : identifiants
   UUIDv7 monotones.

## 6. Risques résiduels principaux

* Fichiers joints non chiffrés dans le conteneur (R10).
* Clé perdue = données perdues, par conception (R07).
* Tests du SDK, des exemples et de Studio non exécutés sous Windows ni Android (seul le
  moteur l'est sous Windows).
* Builds jamais essayés sur appareil réel ; performances mobiles inconnues (R06, R09).
* Synchro LAN protégée seulement par le code d'appairage ; pas de relais Internet (R15, R04).
* Pas d'audit de sécurité externe.
* Prix et documents juridiques non validés (R13, R14).

Registre complet : [RISK_REGISTER.md](../RISK_REGISTER.md).

## 7. Blocages nécessitant l'éditeur

| Blocage | Pourquoi je ne l'ai pas fait |
|---|---|
| Essais sur téléphones Android et PC Windows | aucun appareil physique accessible |
| Clé de signature Android, certificat Windows | secrets de l'éditeur |
| Paire de clés de licence de production et variable `ANATECH_LICENSE_PUBLIC_KEY` | secret de l'éditeur ; ne jamais être généré par un tiers |
| Prix définitifs | décision commerciale (fourchettes proposées dans LICENSING.md) |
| Validation juridique (CLUF, CGV, confidentialité) | juriste requis |
| Licence du code source (dépôt public) | décision de l'éditeur ; « tous droits réservés » provisoire |
| Adresse de contact sécurité | non fournie |
| Release GitHub / renommage du dépôt | actions externes irréversibles non autorisées explicitement |
| Relais de synchro Internet | exigerait un service hébergé (pas de dépendance cloud obligatoire) |

## 8. Liens réels

* Dépôt et branche : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/tree/claude/wizardly-knuth-a0aidk
* Run CI vert : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546
* Artefacts (connexion GitHub requise, conservés 90 jours) :
  * Android : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546/artifacts/16013873344
  * Windows : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546/artifacts/16014134929
  * Linux : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546/artifacts/16014521913
  * Banc d'essai : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546/artifacts/16014432263
  * Rapport de dépendances : https://github.com/chamsoudine-dev/basse-de-donne-ANATECH/actions/runs/47712484546/artifacts/16013484444
* Aucune release GitHub n'a été publiée.

## 9. Installation

Voir [INSTALLATION.md](../INSTALLATION.md) : binaires de la CI (artefacts du run), ou
compilation depuis les sources (`flutter build apk|windows`), et l'outil `anatech` via
`dart build cli`.
