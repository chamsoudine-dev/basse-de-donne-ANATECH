# Contribuer

Le code est actuellement sous licence propriétaire provisoire (voir LICENSE) : les
contributions externes nécessitent l'accord d'AFRICA DIGITAL FACTORY.

## Signaler un problème

Ouvrez un ticket avec : version (Studio → Licence), système (Android x.y / Windows 10/11),
étapes pour reproduire, résultat attendu et obtenu, résultat du contrôle d'intégrité.
**Ne joignez jamais une base réelle, une clé, un mot de passe ou des données personnelles.**
Les vulnérabilités ne passent pas par un ticket public : voir SECURITY.md.

## Proposer une modification

1. Branche dédiée ; un sujet par demande de fusion.
2. Respecter les règles de [docs/DEVELOPER_GUIDE.md](docs/DEVELOPER_GUIDE.md) : intégrité
   d'abord, requêtes paramétrées, aucun secret, tests y compris cas d'échec.
3. Avant d'envoyer : `dart format`, `dart analyze --fatal-infos`, `flutter analyze`, tous
   les tests. La CI doit être verte ; **ne désactivez jamais un test** pour la rendre verte.
4. Mettre à jour la documentation et `CHANGELOG.md` (section « Non publié »).
5. Les décisions d'architecture importantes font l'objet d'un ADR dans `docs/adr/`.
