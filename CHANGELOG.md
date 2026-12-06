# Journal des changements

Format : [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/) ; versions sémantiques.

## [Non publié]

## [0.9.0] — 2026-12-06

Première version complète, candidate à la 1.0 après essais sur appareils réels.

### Ajouté
* ANATECH CORE : moteur sur SQLite3 Multiple Ciphers (tables STRICT, 11 types dont décimal
  exact, relations RESTRICT/CASCADE/SET NULL, plusieurs-à-plusieurs, index, contraintes,
  verrou optimiste, transactions, cache L1, pagination par clé, audit chaîné, contrôle
  d'intégrité, migrations du méta-schéma).
* Conteneur `.afdb` : manifeste versionné, verrou exclusif, médias dédupliqués par SHA-256,
  copie/déplacement/suppression confirmée, changement de clé sans perte.
* Excel Bridge : lecteur/écrivain XLSX en flux, CSV RFC 4180, JSON ; import avec aperçu,
  correspondance, types, doublons, simulation, rapport ; export avec neutralisation des
  formules.
* Sauvegarde `.afdbpack` (ZIP64 ou coffre chiffré), vérification, restauration sûre,
  politique automatique.
* ANATECH SYNC : journal d'opérations, HLC, fusion par champ (additive, LWW, manuelle),
  conflits explicites, paquets `.afsync`, synchronisation LAN chiffrée par code d'appairage.
* Licences Ed25519 hors ligne (Community, Developer, Business) et outil d'émission.
* ANATECH SDK : API asynchrone, rôles et permissions, mots de passe PBKDF2, isolates pour
  sauvegarde/vérification/restauration, notifications de changements.
* ANATECH Studio (Flutter, FR/EN) : accueil, tableau de bord, structure, données, fichiers,
  import/export, sauvegarde, synchronisation, sécurité, paramètres, aide, licence.
* Outil en ligne de commande `anatech`, banc d'essai, exemples (boutique, immobilier, RH).
* CI GitHub Actions : format, analyse, tests, banc d'essai, rapport de dépendances (OSV),
  builds Android, Windows, Linux.
* Documentation complète, ADR 0001–0008, modèle de menaces, registre des risques.

### Corrigé pendant le développement
* Texte obligatoire accepté vide (trouvé par l'exemple RH).
* Délégués de localisation Cupertino manquants en français (Studio).
* Export XLSX lent (compression Dart pur → zlib natif, ×10,6) et export CSV à mémoire
  non bornée.
* Clé de chiffrement appliquée sans vérifier que SQLite sait chiffrer : désormais refusée
  (`invalidState`) au lieu d'écrire en clair.
* Signature Android : clé de l'éditeur via `key.properties` non versionné.
* Identifiants UUIDv7 non monotones dans une même milliseconde : l'ordre d'insertion
  n'était pas garanti (révélé par la CI Windows). Générateur monotone (RFC 9562, compteur
  12 bits) ; tests de régression.

### Limites connues
Voir README (« État réel ») et docs/RISK_REGISTER.md.
