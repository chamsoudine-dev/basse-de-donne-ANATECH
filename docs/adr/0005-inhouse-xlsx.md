# ADR-0005 — Lecture/écriture XLSX maison

**Statut** : accepté (phase 3).

**Contexte** : les paquets Dart XLSX disponibles étaient peu maintenus ou chargeaient tout
le classeur en mémoire.

**Décision** : lecteur en flux (XML événementiel, chaînes partagées, styles de date) et
écrivain en flux (feuille écrite sur disque, `inlineStr`, en-tête figé). Interopérabilité
vérifiée dans les tests avec une implémentation indépendante (openpyxl 3.1.5) dans les deux
sens, et sur 100 000 lignes.

**Conséquences** : pas de dépendance fragile ; pas de support des formules calculées, des
macros (volontaire), ni des formats `.xls` anciens.
