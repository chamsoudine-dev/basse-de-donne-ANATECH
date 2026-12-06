# Modèle de menaces

Méthode : actifs → menaces (STRIDE simplifié) → mesures → risque résiduel.
Échelles : probabilité et impact de 1 (faible) à 5 (très élevé).

## Actifs

1. Données métier dans `database.db` (clients, stocks, paiements, salaires).
2. Fichiers médias (pièces d'identité, titres fonciers, photos).
3. Clés de chiffrement et mots de passe.
4. Sauvegardes `.afdbpack` et paquets de synchro `.afsync`.
5. Intégrité de l'historique (audit) et des montants.
6. Clé privée d'émission des licences (côté éditeur).

## Menaces et mesures

| # | Menace | Mesures en place | Risque résiduel | P | I |
|---|---|---|---|---|---|
| T1 | **Vol de l'appareil** | Chiffrement de la base (option), clé non stockée par défaut ; clé mémorisée seulement dans le stockage sécurisé du système | Base non chiffrée lisible ; médias non chiffrés ; si la clé est mémorisée et l'appareil déverrouillé, accès possible | 3 | 5 |
| T2 | **Accès physique / copie du dossier** | Idem T1 ; verrou de fichier contre l'écriture concurrente | Même que T1 ; le contrôle d'accès par utilisateur ne protège pas contre la copie | 3 | 4 |
| T3 | **Corruption** (coupure de courant, carte SD défaillante, plantage) | WAL + `synchronous=FULL`, transactions atomiques, écritures de fichiers atomiques (tmp + rename), contrôles d'intégrité, sauvegardes vérifiées | Défaillance matérielle qui ment sur fsync ; corruption silencieuse détectée seulement au contrôle | 2 | 5 |
| T4 | **Suppression accidentelle** | Confirmation par saisie du nom pour tables/colonnes/bases ; RESTRICT par défaut sur les relations ; restauration ne remplace jamais sans conserver l'ancienne base ; corbeille : **non implémentée** | Suppression d'un enregistrement récupérable seulement depuis une sauvegarde | 3 | 3 |
| T5 | **Fichier malveillant importé** (exécutable déguisé, XLSX piégé, archive avec `../`) | Signatures binaires, extensions bloquées, taille max, parseurs sans exécution de macros/formules, chemins d'archive validés, formules CSV neutralisées à l'export | Bombe de décompression XLSX : non limitée explicitement (seulement limite de taille de fichier) | 2 | 3 |
| T6 | **Appareil synchronisé compromis** | Paquets liés à l'identifiant du conteneur, idempotence par `change_id`, schéma vérifié, conflits explicites pour montants (`manual`), audit des imports | Un appareil compromis possédant la base peut envoyer des modifications valides : ANATECH ne peut pas distinguer une fraude d'une saisie légitime | 2 | 4 |
| T7 | **Perte de la clé** | Avertissements à la création ; mémorisation optionnelle ; sauvegardes à mot de passe distinct | Aucune récupération possible (par conception) | 3 | 5 |
| T8 | **Erreur humaine** (mauvais import, mauvaise résolution de conflit) | Import simulable et transactionnel, rapport détaillé, audit, sauvegarde automatique (licence) | Erreurs logiques non détectables automatiquement | 4 | 3 |
| T9 | **Attaque sur la synchronisation LAN** (écoute, rejeu, usurpation) | Chiffrement avec le code d'appairage, limite de 5 échecs, serveur arrêté manuellement, idempotence contre le rejeu | Code d'appairage observé par un tiers présent ; pas d'authentification mutuelle par certificat | 2 | 4 |
| T10 | **Paquet de synchro intercepté** (clé USB perdue, messagerie) | Mot de passe de paquet (chiffré) recommandé dans l'interface | Paquet non chiffré lisible | 3 | 4 |
| T11 | **Licence falsifiée** | Signature Ed25519 ; refus d'une licence invalide sans retirer la précédente | Modification du binaire de l'application pour contourner : possible (pas d'obfuscation) | 3 | 2 |
| T12 | **Fuite de la clé privée de licence** | Outil hors ligne, refus d'écriture dans un dépôt git, procédure documentée | Dépend de l'hygiène de l'éditeur | 1 | 4 |
| T13 | **Injection SQL via une application intégratrice** | Requêtes paramétrées, identifiants validés, `selectSql` lecture seule et admin | Faible | 1 | 4 |
| T14 | **Désinstallation Android** | Avertissement dans l'aide et les paramètres ; « Enregistrer une copie » des sauvegardes | Données perdues si aucune copie externe | 3 | 5 |
| T15 | **Expiration de licence bloquant l'accès** | Par conception, seules les fonctions premium s'arrêtent ; export, sauvegarde et restauration toujours disponibles (testé) | Nul | 1 | 5 |

## Risques résiduels principaux (à communiquer aux clients)

1. Médias non chiffrés (T1/T2) — prévu pour une version ultérieure.
2. Clé perdue = données perdues (T7).
3. Pas de corbeille pour les enregistrements supprimés (T4).
4. Sécurité de la synchro LAN limitée au code d'appairage (T9).
5. Pas d'audit de sécurité externe à ce jour.
