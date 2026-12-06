# Architecture de la synchronisation (ANATECH SYNC)

Code : `packages/anatech_core/lib/src/sync/`. Décision : [ADR-0006](adr/0006-sync-op-log-field-merge.md).

La synchronisation est **optionnelle** et **désactivée par défaut**. Aucun serveur n'est
nécessaire : les appareils échangent des fichiers ou se connectent sur le réseau local.

## Concepts

| Élément | Rôle |
|---|---|
| Identifiant d'appareil | UUID aléatoire créé à l'installation (`device.json`) |
| Horloge HLC | horodatage hybride (temps physique + compteur + appareil) : ordre total même avec des horloges décalées |
| `change_id` | UUIDv7 unique par opération : base de l'**idempotence** |
| Journal `_anatech_changes` | chaque écriture (si le suivi est activé) : table, enregistrement, opération, valeurs avant/après par champ, HLC |
| Pairs `_anatech_peers` | dernière modification acquittée par chaque appareil connu |
| Conflits `_anatech_conflicts` | conflits ouverts/résolus, jamais effacés silencieusement |
| Empreintes | SHA-256 des fichiers joints transportés ; le paquet chiffré a son propre HMAC |

## Transports

1. **Fichier `.afsync`** (clé USB, carte SD, partage, messagerie) : même format que les
   sauvegardes (ZIP ou coffre chiffré par mot de passe). Contient les modifications non
   acquittées par le pair, les fichiers joints nécessaires et l'empreinte du schéma.
2. **Réseau local** : l'appareil B lance un serveur HTTP local et affiche un **code
   d'appairage** (10 caractères, 50 bits) ; l'appareil A saisit l'adresse et le code. Les
   échanges sont chiffrés avec ce code ; 5 échecs arrêtent le serveur. Ne jamais l'exposer à
   Internet.
3. **Relais distant** : **non implémenté en v1** (pas de dépendance cloud). L'interface du
   moteur (`exportBundle` / `applyBundle`) permet d'en ajouter un.

## Application d'un paquet

Atomique (une transaction) :

1. Vérification de l'identifiant du conteneur et de l'**empreinte du schéma** : un schéma
   différent est refusé (le schéma n'est pas synchronisé en v1).
2. Pour chaque modification : si `change_id` est déjà connu → ignorée (`alreadyKnown`).
3. Sinon fusion **par champ** :
   * `additive` : on applique la différence (avant → après) : deux ventes sur deux appareils
     décrémentent toutes les deux le stock.
   * `lastWriterWins` : la valeur au HLC le plus récent l'emporte, pour ce champ seulement.
   * `manual` : si les deux côtés ont modifié le champ, un **conflit** est enregistré et la
     valeur locale est conservée jusqu'à décision.
4. Suppression contre modification, suppression bloquée par une relation RESTRICT,
   enregistrement manquant, contrainte d'unicité → conflit explicite.
5. Mise à jour de l'acquittement du pair.

Il n'y a **pas** de « dernier écrit gagne » global.

## Résolution des conflits

`resolve(conflictId, Resolution.keepLocal | takeRemote | custom, customValue:)`. La
décision est journalisée et propagée aux autres appareils comme une modification
« résolution » appliquée d'autorité, pour que tous convergent.

## Compactage

`compact()` vide le contenu des modifications acquittées par tous les pairs connus, mais
**conserve les `change_id` pour toujours** : une ancienne modification relayée par un
troisième appareil n'est jamais appliquée deux fois (sinon un stock additif serait compté
deux fois).

## Garanties testées (`sync_test.dart`)

* Convergence de deux et trois appareils (stock 10, A vend 2, B reçoit 5 → 13 partout).
* Idempotence : même paquet importé plusieurs fois, relais par un tiers.
* Conflits manuels sur montants, résolution propagée.
* Suppression contre modification, RESTRICT.
* Paquet chiffré avec fichiers joints ; paquet d'une autre base ou d'un schéma inconnu refusé
  de façon atomique.
* Synchronisation LAN réelle sur `127.0.0.1` : mauvais code refusé (`wrongKey`), bon code
  accepté.
* Mesures : 18 508 modifications/s appliquées ; ré-application de 20 000 connues en 0,11 s.

## Limites v1

* Le schéma (tables, colonnes) n'est pas synchronisé : il doit être identique sur les
  appareils (créer la base sur un appareil, puis la copier/restaurer sur les autres).
* Pas de relais Internet.
* Le code d'appairage LAN est la seule authentification (pas de certificats).
* Les fichiers joints sont transférés entiers (pas de différentiel).
