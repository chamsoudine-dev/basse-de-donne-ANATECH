# Registre des risques du projet

Mis à jour : 6 décembre 2026 (fin de la phase 11). P = probabilité, I = impact (1–5),
criticité = P × I. Statut : ouvert, maîtrisé, accepté, clos.

## Matrice

```
Impact →     1      2      3      4      5
P 5        .      .      .      .      .
  4        .      .     R08     .      .
  3        .     R11    R04    R10   R01 R07 R14
  2        .      .   R05 R18  R06 R09   R03 R15
  1        .      .      .    R12 R13  R02 R16 R17
```

## Registre

| ID | Risque | P | I | C | Mesures | Statut |
|---|---|---|---|---|---|---|
| R01 | Perte de données par absence de sauvegarde externe (vol, panne, désinstallation Android) | 3 | 5 | 15 | Sauvegardes vérifiées, rappel au tableau de bord, « Enregistrer une copie », sauvegarde automatique (licence) | ouvert (dépend de l'usage) |
| R02 | Corruption de la base par coupure de courant | 1 | 5 | 5 | WAL + fsync complet, tests de corruption et d'interruption | maîtrisé |
| R03 | Restauration d'une sauvegarde endommagée | 2 | 5 | 10 | Vérification SHA-256 avant restauration, base existante conservée | maîtrisé |
| R04 | Données incohérentes après synchronisation (stocks, montants) | 3 | 3 | 9 | Fusion additive pour les stocks, conflits manuels pour l'argent, tests multi-appareils | maîtrisé partiellement (pas de relais distant) |
| R05 | Import Excel erroné | 2 | 3 | 6 | Aperçu, simulation, transaction, rapport ligne par ligne | maîtrisé |
| R06 | Lenteur sur téléphones d'entrée de gamme | 2 | 4 | 8 | Bancs d'essai, pagination par clé, isolates | **ouvert : jamais mesuré sur téléphone** |
| R07 | Perte de clé de chiffrement par le client | 3 | 5 | 15 | Avertissements, mémorisation sécurisée optionnelle | accepté (par conception) |
| R08 | Erreur humaine dans la résolution de conflits | 4 | 3 | 12 | Interface explicite, audit | ouvert |
| R09 | Builds Android/Windows non testés sur appareil réel | 2 | 4 | 8 | CI de build ; tests du moteur exécutés sur Windows en CI (un défaut d'ordre révélé et corrigé) ; tests manuels sur appareils nécessaires | **ouvert** |
| R10 | Fichiers médias non chiffrés | 3 | 4 | 12 | Documenté ; sauvegardes à mot de passe chiffrées | ouvert (évolution prévue) |
| R11 | Contournement de la licence par modification du binaire | 3 | 2 | 6 | Signature Ed25519 ; pas d'obfuscation | accepté |
| R12 | Dépendance à des paquets tiers (sqlite3, archive, cryptography, file_picker) | 1 | 4 | 4 | Versions verrouillées, rapport OSV en CI | maîtrisé |
| R13 | Documents juridiques non validés par un juriste | 1 | 4 | 4 | Marqués « à valider » | **ouvert — bloquant avant vente** |
| R14 | Prix inadaptés au marché | 3 | 5 | 15 | Étude documentée, fourchettes, test de marché recommandé | ouvert — décision commerciale |
| R15 | Synchro LAN exposée à un tiers sur le même réseau | 2 | 5 | 10 | Code d'appairage, chiffrement, limite d'échecs | maîtrisé partiellement |
| R16 | Fuite de la clé privée de licence | 1 | 5 | 5 | Outil hors ligne, refus dans un dépôt git | maîtrisé |
| R17 | Base « chiffrée » écrite en clair si l'application est compilée sans SQLite3 Multiple Ciphers | 1 | 5 | 5 | Le moteur vérifie la bibliothèque et refuse toute clé (`invalidState`) ; test de la bibliothèque en CI | maîtrisé (phase 11) |
| R18 | Différences de comportement entre plateformes (fichiers ouverts, fins de ligne, horloge) | 2 | 3 | 6 | Tests du moteur exécutés sous Windows et Linux en CI | maîtrisé partiellement (pas de tests Android en CI) |

## Revue par phase

* Phases 0–2 (moteur, conteneur) : R02 maîtrisé par les tests de corruption/interruption.
* Phase 3 (Excel) : R05 maîtrisé (20 000 lignes, interopérabilité openpyxl).
* Phase 6 (sauvegarde) : R03 maîtrisé.
* Phase 7 (synchro) : R04 partiellement ; R15 ajouté.
* Phase 9 (Studio, banc d'essai) : deux défauts de performance/mémoire corrigés
  (ZIP natif, écriture tamponnée) ; R06 et R09 restent ouverts faute d'appareils réels.
