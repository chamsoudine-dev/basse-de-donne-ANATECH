# Guide utilisateur — ANATECH Studio

ANATECH Studio gère vos bases de données sur votre téléphone Android ou votre PC Windows,
**sans Internet**. Une base est un dossier `.afdb` qui contient vos données, vos fichiers
joints et son historique. L'application est en français et en anglais (Paramètres → Langue).

> Les binaires actuels n'ont pas encore été essayés sur appareil réel : signalez tout
> problème (voir CONTRIBUTING.md).

## 1. Accueil

* **Nouvelle base** : nom, emplacement (PC), chiffrement facultatif.
* **Ouvrir…** : choisir un dossier `.afdb` (PC) ; sur Android, les bases de l'application
  sont listées automatiquement (« Autres bases du dossier »).
* **Restaurer** : créer une base à partir d'une sauvegarde `.afdbpack`.
* **Bases récentes**, espace occupé, notifications (sauvegardes automatiques, erreurs).

### Chiffrement

Cochez « Chiffrer la base » et saisissez une clé (8 caractères minimum, deux fois).
**Si vous perdez la clé, personne — ni AFRICA DIGITAL FACTORY — ne pourra récupérer les
données.** Vous pouvez demander à l'appareil de la mémoriser dans son stockage sécurisé ;
ne le faites pas sur un appareil partagé. Les fichiers joints ne sont **pas** chiffrés dans
la base (ils le sont dans les sauvegardes protégées par mot de passe).

## 2. Les pages d'une base

| Page | Usage |
|---|---|
| **Tableau de bord** | nombre de lignes, taille, état des sauvegardes et de la synchro, accès rapide aux tables |
| **Structure** | créer/renommer/supprimer des tables et des colonnes, relations, index, liaisons plusieurs-à-plusieurs, politique de conflit |
| **Données** | consulter (pages de 50), rechercher, trier, ajouter, modifier, supprimer ; joindre des fichiers |
| **Fichiers** | tous les fichiers joints, vérification, nettoyage des orphelins |
| **Import / Export** | assistant d'import Excel/CSV/JSON, export d'une table ou de toute la base |
| **Sauvegarde** | sauvegarde manuelle, automatique (licence), historique, vérification, restauration |
| **Synchronisation** | échanges entre appareils par fichier ou réseau local, conflits |
| **Sécurité** | clé de chiffrement, utilisateurs et rôles, contrôle d'intégrité, journal d'audit |

### Types de colonnes

Texte, entier, **décimal exact** (pour l'argent : pas d'erreur d'arrondi), oui/non, date,
heure, date-heure, JSON, fichier, référence vers une autre table. Options : obligatoire,
unique, valeur par défaut, minimum/maximum, liste de valeurs permises.

Supprimer une table ou une colonne demande de **taper son nom** : c'est irréversible
(sauf restauration d'une sauvegarde).

## 3. Importer un fichier Excel

1. Import / Export → Importer → choisir le fichier (`.xlsx`, `.csv`, `.json`).
2. Choisir la feuille ; vérifier l'aperçu.
3. Nouvelle table (types proposés automatiquement) ou table existante.
4. Associer chaque colonne du fichier à une colonne de la table.
5. Doublons : colonnes clés, puis ignorer / mettre à jour / échouer.
6. Erreurs : tout annuler ou ignorer les lignes invalides.
7. **Simuler** d'abord : le rapport indique chaque ligne refusée et pourquoi ; rien n'est
   écrit. Puis importer : tout est fait en une seule transaction.

Les formules Excel ne sont pas recalculées (seule la valeur enregistrée est lue) ; les
macros ne sont jamais exécutées. Le format `.xls` ancien n'est pas pris en charge :
enregistrez-le en `.xlsx`.

## 4. Sauvegarder — à faire régulièrement

* **Sauvegarde** → Sauvegarder maintenant : la sauvegarde est vérifiée après écriture.
* Mettez un **mot de passe** si la sauvegarde quitte l'appareil.
* **Enregistrer une copie** : copiez-la sur une clé USB, une carte SD, un autre PC.
  Sur Android, désinstaller Studio efface les bases de l'application.
* Restaurer crée une **nouvelle** base : la base actuelle n'est jamais écrasée.
* La sauvegarde, l'export et la restauration restent disponibles même si votre licence
  expire.

## 5. Synchroniser deux appareils

1. Créez la base sur un appareil, puis restaurez une sauvegarde de cette base sur l'autre
   (les deux doivent avoir la même structure).
2. Activez le suivi des modifications sur les deux (page Synchronisation).
3. **Par fichier** : Exporter un paquet `.afsync` (avec mot de passe), le transporter,
   l'importer sur l'autre appareil, puis faire l'inverse.
4. **Réseau local** (licence Business) : sur l'appareil B, « Démarrer le serveur » affiche
   une adresse et un code ; sur A, saisir l'adresse et le code. Même Wi-Fi uniquement.
5. **Conflits** : si deux appareils ont modifié le même montant, rien n'est écrasé ; la
   page liste le conflit et vous choisissez la valeur. Les stocks marqués « additifs »
   se combinent automatiquement.

## 6. Utilisateurs

Sécurité → Utilisateurs : créer un administrateur d'abord, puis des comptes « éditeur »
ou « lecteur ». Dès qu'un utilisateur existe, la base demande une connexion à l'ouverture.
Ce contrôle protège dans l'application : pour protéger le fichier lui-même, chiffrez la base.

## 7. En cas de problème

| Message | Que faire |
|---|---|
| Clé incorrecte | vérifier majuscules/minuscules ; sans la clé, restaurer une sauvegarde non chiffrée si elle existe |
| Base ouverte par un autre programme | fermer l'autre fenêtre ou programme |
| Base endommagée / contrôle d'intégrité en échec | restaurer la dernière sauvegarde vérifiée |
| Fichier joint manquant | restaurer une sauvegarde qui inclut les médias |
| Fonction réservée à une licence | voir Licence ; vos données restent accessibles |

L'aide intégrée (icône « ? ») reprend ces informations.
