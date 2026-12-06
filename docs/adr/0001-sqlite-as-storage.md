# ADR-0001 — SQLite comme moteur de stockage

**Statut** : accepté (phase 0).

**Contexte** : il faut un stockage local fiable (transactions ACID, résistance aux coupures),
portable Android/Windows/Linux, sans serveur, embarquable dans plusieurs applications.

**Options** : (a) moteur maison sur fichiers ; (b) SQLite ; (c) base objet embarquée
(Isar, ObjectBox, Realm) ; (d) Hive/clé-valeur.

**Décision** : SQLite (b), enveloppé par ANATECH CORE (catalogue, types, validation, audit,
synchro, conteneur). Écrire un moteur ACID de zéro (a) ferait courir un risque inacceptable
sur l'intégrité. (c)/(d) imposent un schéma compilé ou n'offrent pas SQL/relations/contraintes,
et certaines ne sont plus maintenues.

**Conséquences** : robustesse éprouvée (WAL, fsync), requêtes SQL ; la valeur ajoutée
d'ANATECH est la couche autour (schéma dynamique, conteneur, sauvegarde, Excel, synchro,
sécurité). Le format interne reste lisible par des outils SQLite standards (récupération
possible sans ANATECH si la base n'est pas chiffrée).
