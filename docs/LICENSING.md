# Licences, éditions et étude de prix

> **Statut : proposition.** Les prix ci-dessous sont des **fourchettes de travail** issues
> d'une étude documentaire limitée. Le prix final est une **décision commerciale**
> d'AFRICA DIGITAL FACTORY, à valider par un test de marché. Les documents juridiques
> associés sont des **brouillons à faire valider par un juriste**.

## 1. Règle fondamentale : vos données vous appartiennent

Quel que soit l'état de la licence (absente, expirée, invalide, révoquée) :
lire, modifier, exporter (CSV, XLSX, JSON), sauvegarder, vérifier et restaurer restent
**toujours possibles**. Seules les fonctions de confort ou d'entreprise s'arrêtent.
Cette règle est appliquée dans le code (`license.dart` : ces opérations ne sont pas des
`Feature`) et **testée** (`expired license: premium off, data access unaffected`,
`community edition: … data never blocked`).

## 2. Éditions implémentées

| Fonction | Community | Developer | Business |
|---|:-:|:-:|:-:|
| Bases, tables, relations, données, fichiers, chiffrement | ✔ | ✔ | ✔ |
| Import/export Excel, CSV, JSON | ✔ | ✔ | ✔ |
| Sauvegarde manuelle, restauration, intégrité, audit | ✔ | ✔ | ✔ |
| Utilisateurs et rôles | ✔ | ✔ | ✔ |
| Synchronisation par fichier avec **un** autre appareil | ✔ | ✔ | ✔ |
| Bases ouvertes simultanément | 3 | illimité | illimité |
| Sauvegardes automatiques planifiées | — | ✔ | ✔ |
| Redistribution du SDK dans une application commerciale | — | ✔ | — |
| Synchronisation multi-appareils (plus d'un pair) | — | — | ✔ |
| Synchronisation réseau local | — | — | ✔ |
| Export de l'audit pour conformité | — | — | ✔ |

(`Feature.auditExport` est déclaré mais aucun écran ne l'utilise encore en v1.)

## 3. Mécanisme technique

* Licence = JSON signé **Ed25519** (édition, titulaire, dates, nombre d'appareils,
  appareils autorisés, fonctions supplémentaires). Vérifiée **hors ligne**
  ([ADR-0008](adr/0008-offline-ed25519-licenses.md)).
* Une licence invalide est refusée et l'ancienne reste en place ; une licence expirée
  retombe en Community sans toucher aux données.
* Pas de serveur d'activation ni de révocation en ligne en v1.

### Procédure d'émission (éditeur)

Sur un poste de confiance, **hors de tout dépôt git** :

```bash
cd packages/anatech_core
dart run tool/license_issuer.dart genkey ~/anatech-keys        # dossier HORS du dépôt
dart run tool/license_issuer.dart sign --key ~/anatech-keys/anatech_license_private.key --id ADF-2026-0001 \
  --edition business --licensee "Client SARL" --days 365 --devices 3 --out client-license.json
dart run tool/license_issuer.dart verify --pub ~/anatech-keys/anatech_license_public.b64 client-license.json
```

Option `--device <id>` (répétable) pour lier la licence à des appareils. L'outil refuse
d'écrire une clé privée dans un dépôt git. La clé publique est injectée au
build (`--dart-define=ANATECH_LICENSE_PUBLIC_KEY=…`, variable de dépôt en CI).
**Aucune paire de clés n'a été générée pour la production** : c'est à l'éditeur de le faire.
Perte de la clé privée = impossible d'émettre de nouvelles licences pour les binaires
existants ; fuite = n'importe qui peut en émettre (changer de clé et republier).

## 4. Étude de marché (décembre 2026)

### Sources consultées

| Source | Information | Fiabilité |
|---|---|---|
| sqlite.org — *SQLite Encryption Extension* (sqlite.org/com/see.html) | licence perpétuelle SEE : **2 000 USD** une fois, code source | officielle, prix publié |
| ObjectBox (objectbox.io/sync) | base embarquée gratuite (Apache 2.0) ; **Sync sur devis** | officielle, prix non publié |
| Couchbase (couchbase.com/pricing) | Couchbase Lite Enterprise **sur devis** | officielle, prix non publié |
| Kolonell, blog (kolonell.com) | logiciels de gestion SaaS à Dakar : **10 000 à 40 000 FCFA / utilisateur / mois** ; CRM à Abidjan : **15 000 à 60 000 FCFA / utilisateur / mois** ; logiciel sur mesure : **6 à 25 M FCFA** | estimations d'un prestataire, **non vérifiées** |

Constats :

1. Les moteurs embarqués concurrents sont **gratuits pour le cœur** ; la valeur payante est
   la synchronisation, le support et le chiffrement.
2. Aucun éditeur local ne publie de prix FCFA comparables pour une base de données
   embarquée ; la comparaison se fait plutôt avec les **logiciels de gestion** payés au mois.
3. Le pouvoir d'achat des PME et indépendants ciblés impose un paiement **faible et
   régulier** (Mobile Money), ou un achat unique modeste.

### Fourchettes proposées (à valider)

| Édition | Cible | Proposition |
|---|---|---|
| Community | particuliers, petits commerces, évaluation | **gratuit** |
| Developer | développeurs intégrant le SDK | 50 000 – 150 000 FCFA / an / développeur, redistribution incluse |
| Business | PME multi-postes | 5 000 – 15 000 FCFA / appareil / mois, ou 50 000 – 150 000 FCFA / appareil / an |

Logique : Business reste **sous** le bas de la fourchette SaaS locale (10 000 FCFA /
utilisateur / mois) car le produit ne fournit ni hébergement ni application métier ;
Developer reste très en dessous du prix SEE (2 000 USD ≈ 1,2 M FCFA) car il cible des
développeurs indépendants.

### Méthode de validation recommandée

1. Entretiens avec 10 à 20 clients cibles (commerçants, agences immobilières, RH de PME).
2. Offre pilote à 3 niveaux de prix sur 3 mois ; mesurer conversion et abandon.
3. Vérifier les frais Mobile Money et la TVA applicable par pays (juriste/comptable).

## 5. Décisions en attente de l'éditeur

* Prix définitifs et devises (FCFA UEMOA/CEMAC, autres).
* Moyens de paiement et facturation.
* Durée, renouvellement, remboursement (voir [legal/](legal/)).
* Licence du code source du dépôt (actuellement « tous droits réservés », voir LICENSE).
