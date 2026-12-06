# ADR-0004 — Archives chiffrées = coffre SQLite chiffré

**Statut** : accepté (phase 6).

**Mesures** : AES-GCM en Dart pur ≈ 6,6 Mo/s ; coffre SQLite chiffré (sqlite3mc natif)
≈ 190 Mo/s en écriture, 135 Mo/s en lecture, sur la machine de développement.

**Décision** : une sauvegarde ou un paquet de synchro avec mot de passe est un fichier SQLite
chiffré (tables `entries` et `chunks` de 1 Mo). Sans mot de passe : ZIP standard. Le type est
détecté par la signature (`PK\x03\x04` = ZIP).

**Conséquences** : chiffrement rapide et éprouvé ; pas de compression dans le coffre
(archive ~1,4× plus grosse, mesuré) ; un ZIP non chiffré reste ouvrable par tout outil.
