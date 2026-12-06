# ADR-0008 — Licences signées Ed25519 vérifiées hors ligne

**Statut** : accepté (phase 10).

**Contexte** : clients souvent sans connexion fiable ; l'expiration ne doit jamais bloquer
l'accès aux données.

**Décision** : licence = JSON canonique signé Ed25519 par la clé privée de l'éditeur
(outil hors ligne `tool/license_issuer.dart`). L'application ne contient que la clé
publique, injectée au build (`--dart-define=ANATECH_LICENSE_PUBLIC_KEY`). Éditions et
fonctions dérivées de la licence ; rattachement optionnel à des identifiants d'appareils.

**Conséquences** : aucune dépendance réseau ; une licence ne peut être forgée sans la clé
privée ; révocation et activation en ligne **non implémentées** (décision d'infrastructure
de l'éditeur) ; contournement par modification du binaire possible (risque accepté R11).
