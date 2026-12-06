# Performances mesurées

Tous les chiffres ci-dessous ont été **mesurés** avec `packages/anatech_core/benchmark/benchmark.dart`
(aucune extrapolation). Ils dépendent de la machine : reproduisez-les sur vos appareils cibles.

```bash
cd packages/anatech_core
dart run benchmark/benchmark.dart --rows 100000 --out results.json
```

La CI exécute le même banc avec 50 000 lignes et publie `benchmark-results.json` en artefact.

## Machine de mesure (6 décembre 2026)

Conteneur Linux x86-64, 4 vCPU, Dart 3.14.2 (JIT, `dart run`), SQLite3 Multiple Ciphers 2.7.1
(SQLite 3.54.1), disque du conteneur cloud. **Pas de mesure sur téléphone Android ni sur
PC Windows à ce jour** (voir « À faire »).

Jeu de données : table `produits` à 7 colonnes (texte unique, texte, catégorie indexée,
décimal, entier, booléen, date), 100 000 lignes + 500.

## Résultats (100 000 lignes)

| Opération | Durée | Débit |
|---|---:|---:|
| Insertion de 100 000 lignes (1 transaction) | 6,60 s | 15 143 lignes/s |
| Insertion de 500 lignes, 1 transaction chacune (fsync) | 0,14 s | 3 479 lignes/s |
| Lecture par id, 20 000 ids aléatoires (cache manqué) | 0,35 s | 56 576 lectures/s |
| Lecture par id, 1 000 ids « chauds » (cache L1) | 7 ms | 2 840 909 lectures/s |
| Requête filtre indexé (100 requêtes de 100 lignes) | 0,27 s | 368 requêtes/s |
| Requête sur clé unique (1 000 requêtes) | 24 ms | 41 217 requêtes/s |
| Filtre non indexé `prix < 5000` + total | 17 ms | — |
| Recherche texte `LIKE` (parcours complet) | 22 ms | — |
| Page à l'offset 50 000 | 52 ms | — |
| Parcours complet (pagination par clé) | 1,51 s | 66 184 lignes/s |
| `count(*)` | 0,8 ms | — |
| Mise à jour de 10 000 lignes (1 transaction) | 0,54 s | 18 691 lignes/s |
| Export CSV 100 000 lignes | 2,06 s | 48 584 lignes/s |
| Export XLSX 100 000 lignes | 5,18 s | 19 309 lignes/s |
| Import CSV 100 000 lignes (nouvelle table, 1 transaction) | 6,74 s | 14 833 lignes/s |
| Import XLSX 100 000 lignes | 10,49 s | 9 534 lignes/s |
| Import de 50 fichiers de 1 Mo (hachage + copie) | 1,31 s | 38 fichiers/s |
| Sauvegarde (instantané + archive + vérification), base 29,8 Mo + 50 Mo de médias | 4,46 s | — |
| Vérification de la sauvegarde | 1,24 s | — |
| Restauration dans un nouvel emplacement | 1,52 s | — |
| Sauvegarde chiffrée (mot de passe) | 10,40 s | — |
| Insertion de 50 000 lignes dans une base chiffrée | 3,48 s | 14 354 lignes/s |
| Parcours de 50 000 lignes chiffrées | 2,38 s | 20 981 lignes/s |
| Insertion de 20 000 lignes avec suivi de synchronisation | 1,51 s | 13 252 lignes/s |
| Construction d'un paquet de synchro (20 000 modifications) | 0,15 s | — |
| Application du paquet sur un autre appareil | 1,08 s | 18 508 modifs/s |
| Ré-application du même paquet (idempotence, 20 000 « déjà connues ») | 0,11 s | — |
| Contrôle d'intégrité complet | 0,16 s | — |

Tailles : base 29,8 Mo ; CSV 16,3 Mo ; XLSX 8,0 Mo ; sauvegarde 59,8 Mo ; sauvegarde
chiffrée 82,9 Mo (le coffre chiffré ne compresse pas). Lignes restaurées : 100 500 / 100 500.

## Contrôle croisé : runner GitHub Actions (50 000 lignes)

Mesure de la CI (run 47710443774, `ubuntu-latest`, 4 CPU, même code) : insertion 12 215
lignes/s ; lecture par id 50 290/s ; parcours 101 858 lignes/s ; export CSV 72 487 lignes/s ;
export XLSX 23 562 lignes/s ; import CSV 13 278 lignes/s ; import XLSX 8 194 lignes/s ;
sauvegarde 3,28 s ; vérification 0,84 s ; restauration 0,94 s ; sauvegarde chiffrée 7,88 s ;
application d'un paquet de synchro 14 906 modifications/s ; contrôle d'intégrité 69 ms.
Ordres de grandeur cohérents avec la machine de développement.

## Améliorations apportées grâce à ces mesures

| Problème mesuré | Cause | Correction | Avant → après |
|---|---|---|---|
| Export XLSX très lent | compression ZIP en Dart pur (package:archive) | écriture ZIP en streaming sur zlib natif ([ADR-0007](adr/0007-native-zlib-zip-writer.md)) | 1 821 → 19 309 lignes/s |
| Export CSV lent et **mémoire non bornée** | `IOSink` écrit dans une boucle sans `await` : tout le fichier restait en mémoire | écrivain synchrone tamponné (1 Mo) | 10 035 → 48 584 lignes/s |

## Limites constatées et conseils

* **Une transaction par écriture coûte cher** (fsync, `synchronous=FULL`) : ~3 500 écritures/s
  ici, beaucoup moins sur une carte SD ou un téléphone d'entrée de gamme. Groupez les
  écritures dans `transaction()`.
* `offset` profond : coût linéaire (52 ms à 50 000). Pour parcourir, utilisez `scan()`.
* Recherche texte : `LIKE` sans index (parcours complet, 22 ms pour 100 000 lignes).
  Pas d'index plein texte (FTS5) en v1.
* La sauvegarde chiffrée est ~2,3× plus lente et ~1,4× plus volumineuse que la sauvegarde
  ZIP (pas de compression dans le coffre).
* L'import s'exécute sur l'isolate appelant : sur téléphone, un gros import fige l'écran
  pendant sa durée (Studio affiche une boîte de progression).

## Limites de volume documentées (testées)

| Élément | Valeur testée | Limite théorique |
|---|---|---|
| Lignes par table | 100 500 (banc), 20 000 (tests unitaires d'import) | ~2^64 lignes (SQLite), en pratique l'espace disque |
| Taille d'un fichier média | 1 Mo (banc), 3 Mo (tests ZIP) | 2 Go par politique (`FilePolicy`) |
| Entrées dans une archive | 70 000 (test ZIP64) | ZIP64 |
| Résultat de requête | 100 000 lignes max par appel | utiliser `scan()` au-delà |

## À faire

* Mesurer sur un téléphone Android d'entrée de gamme et un PC Windows (les binaires sont
  produits par la CI ; la mesure nécessite un appareil physique).
* Banc d'essai à 1 million de lignes.
