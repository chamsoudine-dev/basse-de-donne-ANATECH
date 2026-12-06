# ADR-0007 — Écriture ZIP en streaming sur zlib natif

**Statut** : accepté (phase 9).

**Contexte** : le banc d'essai a mesuré 35 s pour compresser un XLSX de 100 000 lignes avec
l'encodeur Dart pur de `package:archive` (même encodeur pour les sauvegardes).

**Décision** : `ZipStreamWriter` : deflate brut via `ZLibEncoder(raw: true)` de `dart:io`
(zlib natif), CRC-32 et SHA-256 calculés en une seule passe, en-têtes locaux corrigés en
place, ZIP64 (sauvegardes) ou ZIP classique (XLSX). La lecture reste sur `package:archive`.

**Vérification** : tests de relecture par `package:archive`, Python `zipfile` (`testzip`) et
openpyxl ; 70 000 entrées (enregistrements de fin ZIP64).

**Résultat mesuré** : export XLSX 1 821 → 19 309 lignes/s.
