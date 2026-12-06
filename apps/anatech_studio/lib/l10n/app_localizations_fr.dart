// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get about => 'À propos';

  @override
  String get accessControlHelp =>
      'Utilisateurs et rôles optionnels pour cette base. Dès qu\'un utilisateur existe, une connexion est demandée à l\'ouverture. Les mots de passe sont stockés uniquement sous forme d\'empreintes PBKDF2. Cela protège contre un accès occasionnel, pas contre quelqu\'un qui copie le fichier : utilisez le chiffrement pour cela.';

  @override
  String get actions => 'Actions';

  @override
  String get addColumn => 'Ajouter une colonne';

  @override
  String get addIndex => 'Ajouter un index';

  @override
  String get addRecord => 'Nouvel enregistrement';

  @override
  String get addUser => 'Ajouter un utilisateur';

  @override
  String get allCategories => 'Toutes les catégories';

  @override
  String get allChanges => 'Toutes les modifications';

  @override
  String get allTables => 'Toutes les tables';

  @override
  String get allowedValues => 'Valeurs autorisées';

  @override
  String get apply => 'Appliquer';

  @override
  String auditChainBroken(int seq) {
    return 'Chaîne d\'audit rompue à l\'entrée n°$seq : le journal a été modifié hors d\'ANATECH';
  }

  @override
  String get auditChainOk => 'Chaîne d\'audit intacte';

  @override
  String get auditLog => 'Journal d\'audit';

  @override
  String get autoBackup => 'Sauvegardes automatiques';

  @override
  String autoBackupDone(String path) {
    return 'Sauvegarde automatique créée : $path';
  }

  @override
  String autoBackupEvery(int hours) {
    return 'Sauvegarde automatique toutes les $hours h';
  }

  @override
  String autoBackupFailed(String error) {
    return 'Échec de la sauvegarde automatique : $error';
  }

  @override
  String get autoBackupOff => 'Sauvegardes automatiques désactivées';

  @override
  String get backingUp => 'Création et vérification de la sauvegarde…';

  @override
  String get backup => 'Sauvegarde';

  @override
  String get backupAdvice =>
      'Aucune sauvegarde : créez-en une et gardez une copie hors de cet appareil.';

  @override
  String backupCreated(String path) {
    return 'Sauvegarde créée : $path';
  }

  @override
  String get backupCreatedTitle => 'Sauvegarde créée et vérifiée';

  @override
  String get backupHelp =>
      'Un instantané cohérent de la base (et de ses fichiers) est rassemblé dans un fichier .afdbpack unique, puis relu et vérifié.';

  @override
  String backupInfo(String date, int tables, int rows, int entries) {
    return 'Créée le $date\n$tables tables, $rows lignes, $entries fichiers dans l\'archive';
  }

  @override
  String get backupInvalid => 'Sauvegarde endommagée ou illisible';

  @override
  String get backupNow => 'Sauvegarder maintenant';

  @override
  String get backupPassword => 'Mot de passe de la sauvegarde';

  @override
  String get backupPasswordHelp =>
      'Si renseigné, la sauvegarde est chiffrée. Sans ce mot de passe, elle ne pourra pas être restaurée.';

  @override
  String get backupPasswordOptional => 'Mot de passe (facultatif)';

  @override
  String get backupValid => 'Sauvegarde vérifiée';

  @override
  String get blobNotEditable => 'Valeur binaire : non modifiable ici';

  @override
  String get bundlePassword => 'Mot de passe du paquet';

  @override
  String get bundlePasswordHelp =>
      'Recommandé si le fichier passe par clé USB, e-mail ou messagerie';

  @override
  String get cancel => 'Annuler';

  @override
  String get catAttachments => 'Pièces jointes';

  @override
  String get catAudio => 'Audio';

  @override
  String get catDocuments => 'Documents';

  @override
  String get catImages => 'Images';

  @override
  String get catVideo => 'Vidéos';

  @override
  String get change => 'Modifier';

  @override
  String get changeKey => 'Changer la clé';

  @override
  String get checkIntegrity => 'Vérifier l\'intégrité';

  @override
  String get checking => 'Vérification…';

  @override
  String get chooseFile => 'Choisir un fichier';

  @override
  String get chooseFileToImport => 'Choisir un fichier (Excel, CSV, JSON)';

  @override
  String get cleanOrphans => 'Supprimer les fichiers orphelins';

  @override
  String get cleaning => 'Nettoyage…';

  @override
  String get closeDatabase => 'Fermer la base';

  @override
  String get columnName => 'Nom de la colonne';

  @override
  String get columns => 'Colonnes';

  @override
  String columnsCount(int n) {
    return '$n colonne(s)';
  }

  @override
  String get commaSeparated => 'Séparez les valeurs par des virgules';

  @override
  String get compactLog => 'Compacter le journal des modifications';

  @override
  String get compactLogHelp =>
      'Supprime le contenu des modifications déjà reçues par tous les appareils connus. Les identifiants sont conservés pour qu\'aucune modification ne soit appliquée deux fois.';

  @override
  String compacted(int n) {
    return '$n modification(s) compactée(s)';
  }

  @override
  String get computing => 'Calcul…';

  @override
  String get configure => 'Configurer';

  @override
  String get confirm => 'Confirmer';

  @override
  String get confirmKey => 'Confirmer la clé';

  @override
  String get confirmPassword => 'Confirmer le mot de passe';

  @override
  String get conflictPolicy => 'Politique de conflit de synchronisation';

  @override
  String conflicts(int n) {
    return 'Conflits ($n)';
  }

  @override
  String get conflictsHelp =>
      'Quand deux appareils ont modifié différemment la même valeur, rien n\'est écrasé en silence : choisissez ici la bonne valeur.';

  @override
  String get container => 'Conteneur';

  @override
  String get copyBackupAdvice =>
      'La sauvegarde est rangée dans le dossier de la base. Enregistrez une copie ailleurs (clé USB, ordinateur, dossier cloud) pour qu\'elle survive à la perte de cet appareil.';

  @override
  String corruptedFiles(int n) {
    return '$n fichier(s) endommagé(s)';
  }

  @override
  String get create => 'Créer';

  @override
  String get createBackup => 'Créer la sauvegarde';

  @override
  String get createdAt => 'Créé le';

  @override
  String get creating => 'Création…';

  @override
  String get currentKey => 'Clé actuelle';

  @override
  String get dark => 'Sombre';

  @override
  String get dashboard => 'Tableau de bord';

  @override
  String get dataFolder => 'Données de l\'application';

  @override
  String get dataNeverLocked =>
      'Quel que soit l\'état de la licence (aucune, expirée, retirée), vos données restent lisibles, exportables et récupérables.';

  @override
  String get databaseClosed => 'La base est fermée.';

  @override
  String get databaseName => 'Nom de la base';

  @override
  String get databasesFolder => 'Dossier des bases';

  @override
  String get databasesFolderHelpAndroid =>
      'Sur Android, les bases sont dans le stockage privé de l\'application. Elles sont supprimées si l\'application est désinstallée : gardez des sauvegardes (Enregistrer une copie) hors de l\'application.';

  @override
  String get databasesFolderHelpDesktop =>
      'Les nouvelles bases sont créées ici. La désinstallation de Studio ne supprime jamais ce dossier.';

  @override
  String decimalHelp(int scale) {
    return 'Décimal exact, $scale chiffre(s) après la virgule';
  }

  @override
  String get decimals => 'Décimales';

  @override
  String get defaultValue => 'Valeur par défaut';

  @override
  String get delete => 'Supprimer';

  @override
  String get deleteFile => 'Supprimer le fichier';

  @override
  String deleteFileWarning(String name) {
    return 'Supprimer « $name » ? Action irréversible (sauf depuis une sauvegarde).';
  }

  @override
  String get deleteRecord => 'Supprimer l\'enregistrement';

  @override
  String get deleteRecordWarning =>
      'Supprimer cet enregistrement ? Les enregistrements liés sont traités selon la règle de chaque relation.';

  @override
  String get deviceId => 'Identifiant de l\'appareil';

  @override
  String get devices => 'Appareils connus';

  @override
  String get disable => 'Désactiver';

  @override
  String get disabled => 'Désactivé';

  @override
  String get dropColumn => 'Supprimer la colonne';

  @override
  String dropColumnWarning(String name) {
    return 'Toutes les valeurs de « $name » seront perdues. Saisissez le nom de la colonne pour confirmer.';
  }

  @override
  String get dropTable => 'Supprimer la table';

  @override
  String dropTableWarning(String name, int rows) {
    return 'La table « $name » et ses $rows ligne(s) seront supprimées. Saisissez le nom de la table pour confirmer.';
  }

  @override
  String get dupFail => 'Arrêter l\'import';

  @override
  String get dupInsertAll => 'Insérer quand même (pas de détection)';

  @override
  String get dupSkip => 'Ignorer les doublons';

  @override
  String get dupUpdate => 'Mettre à jour les existants';

  @override
  String get duplicates => 'Doublons';

  @override
  String get duplicatesAndErrors => 'Doublons et erreurs';

  @override
  String get edit => 'Modifier';

  @override
  String get editColumn => 'Modifier la colonne';

  @override
  String get editRecord => 'Modifier l\'enregistrement';

  @override
  String editionName(String edition) {
    return 'Édition : $edition';
  }

  @override
  String get enable => 'Activer';

  @override
  String get enableEncryption => 'Chiffrer';

  @override
  String get enabled => 'Activé';

  @override
  String get encryptDatabase => 'Chiffrer la base';

  @override
  String get encryptHint =>
      'AES-256 (format SQLCipher). Les fichiers joints aux enregistrements ne sont pas chiffrés en v1.';

  @override
  String encryptedDatabase(String name) {
    return '« $name » est chiffrée';
  }

  @override
  String get encryptedInfo =>
      'Le fichier de la base est chiffré (AES-256). Les fichiers médias joints ne sont pas chiffrés dans cette version.';

  @override
  String get encryption => 'Chiffrement';

  @override
  String get encryptionKey => 'Clé de chiffrement';

  @override
  String get encryptionUpdated => 'Chiffrement mis à jour';

  @override
  String get errAbortAll => 'Ne rien importer si une ligne est invalide';

  @override
  String get errAlreadyExists => 'Cet élément existe déjà.';

  @override
  String get errConfirmation => 'Cette action demande une confirmation explicite.';

  @override
  String get errConstraint =>
      'Une règle de la base a refusé la modification (valeur unique, relation…).';

  @override
  String get errCorrupted =>
      'Les données semblent endommagées. Restaurez une sauvegarde ou contactez le support.';

  @override
  String get errFormat => 'Le format du fichier n\'est pas reconnu.';

  @override
  String get errGeneric => 'L\'opération a échoué.';

  @override
  String get errIo => 'Erreur de stockage (disque plein, support retiré, droits…).';

  @override
  String get errLicense => 'Cette fonction nécessite une licence. Vos données restent disponibles.';

  @override
  String get errLocked => 'La base est utilisée par un autre programme ou une autre fenêtre.';

  @override
  String get errNotFound => 'Introuvable.';

  @override
  String get errPermission => 'Vous n\'avez pas le droit d\'effectuer cette action.';

  @override
  String get errSkipInvalid => 'Importer les lignes valides, signaler les invalides';

  @override
  String get errSync => 'Synchronisation refusée.';

  @override
  String errUnexpected(String error) {
    return 'Erreur inattendue : $error';
  }

  @override
  String get errUnsupportedVersion =>
      'Créé par une version plus récente d\'ANATECH : mettez l\'application à jour.';

  @override
  String get errValidation => 'Valeur invalide.';

  @override
  String get errVersionConflict =>
      'Cet enregistrement a été modifié entre-temps. Rechargez et réessayez.';

  @override
  String get errWrongKey => 'Clé de chiffrement incorrecte.';

  @override
  String get error => 'Erreur';

  @override
  String everyHours(int hours) {
    return 'Toutes les $hours h';
  }

  @override
  String get existingTable => 'Table existante';

  @override
  String get expires => 'Expire le';

  @override
  String get explorer => 'Structure';

  @override
  String get export => 'Exporter';

  @override
  String get exportAllExcel => 'Toute la base en Excel';

  @override
  String get exportAllJson => 'Toute la base en JSON';

  @override
  String get exportChanges => 'Exporter les modifications';

  @override
  String get exportDatabase => 'Exporter toute la base';

  @override
  String get exportDatabaseHelp =>
      'Excel : une feuille par table plus une feuille _schema. JSON : export complet et réimportable. Aucun des deux ne remplace une sauvegarde (.afdbpack).';

  @override
  String get exportTable => 'Exporter une table';

  @override
  String get exportTableMedia => 'Exporter ses fichiers';

  @override
  String exportedTo(String path) {
    return 'Exporté vers $path';
  }

  @override
  String get exporting => 'Export…';

  @override
  String get featAudit => 'Export du journal d\'audit';

  @override
  String get featAutoBackup => 'Sauvegardes automatiques';

  @override
  String get featLanSync => 'Synchronisation réseau local';

  @override
  String get featMultiDevice => 'Synchronisation multi-appareils';

  @override
  String get featSdk => 'Redistribution du SDK dans vos applications';

  @override
  String get featUnlimited => 'Bases ouvertes illimitées';

  @override
  String get featureNeedsLicense => 'Disponible avec une licence Developer ou Business.';

  @override
  String get features => 'Fonctions :';

  @override
  String fileImported(String name) {
    return 'Fichier ajouté : $name';
  }

  @override
  String fileInUse(int uses) {
    return 'Ce fichier est utilisé par $uses enregistrement(s). Le supprimer quand même ? Les références seront effacées.';
  }

  @override
  String get fileMissing => 'fichier absent';

  @override
  String get files => 'Fichiers';

  @override
  String get filesOk => 'Tous les fichiers sont intacts';

  @override
  String get filesProblems => 'Problèmes détectés';

  @override
  String get first500 => '500 premiers enregistrements seulement';

  @override
  String get firstColumn => 'Première colonne';

  @override
  String get firstUserWarning =>
      'Le premier utilisateur est administrateur. Ensuite, une connexion sera demandée pour ouvrir la base. Ne perdez pas ce mot de passe.';

  @override
  String get forDevice => 'Pour l\'appareil';

  @override
  String get forget => 'Retirer de la liste';

  @override
  String get formatVersion => 'Format';

  @override
  String freed(String size) {
    return '$size libérés';
  }

  @override
  String get help => 'Aide';

  @override
  String get helpBackup =>
      'Utilisez Sauvegarde > Sauvegarder maintenant. Une sauvegarde est un fichier .afdbpack contenant une copie cohérente de la base et de ses fichiers ; elle est vérifiée juste après sa création. Gardez des copies hors de l\'appareil. Une restauration crée toujours d\'abord une nouvelle base : la base actuelle n\'est jamais écrasée en silence.';

  @override
  String get helpBackupTitle => 'Sauvegardes';

  @override
  String get helpExcel =>
      'Excel, CSV et JSON servent aux échanges : importez un fichier (aperçu, choix de la feuille, correspondance des colonnes, gestion des doublons, simulation d\'abord) et exportez des tables ou toute la base. Les données elles-mêmes restent toujours dans la base ANATECH.';

  @override
  String get helpExcelTitle => 'Excel et CSV';

  @override
  String get helpLicense =>
      'L\'édition Community est gratuite. Les licences Developer et Business débloquent des fonctions supplémentaires. Une licence est vérifiée hors ligne. À l\'expiration, seules les fonctions premium s\'arrêtent ; lire, exporter, sauvegarder et restaurer vos données restent toujours possibles.';

  @override
  String get helpLicenseTitle => 'Licences';

  @override
  String get helpSecurity =>
      'Chiffrez les bases sensibles (AES-256). Conservez la clé en lieu sûr : sans elle, personne ne peut récupérer les données. Vous pouvez laisser Studio mémoriser la clé dans le stockage sécurisé du système sur cet appareil. Ajoutez des utilisateurs et des rôles pour contrôler qui fait quoi.';

  @override
  String get helpSecurityTitle => 'Sécurité';

  @override
  String get helpSync =>
      'La synchronisation est optionnelle. Activez le suivi des modifications sur chaque appareil, puis échangez des fichiers .afsync (clé USB, dossier partagé, messagerie) ou synchronisez sur le réseau local avec un code d\'appairage. Les quantités de type stock peuvent se cumuler ; les conflits sur les valeurs sensibles attendent votre décision.';

  @override
  String get helpSyncTitle => 'Synchronisation';

  @override
  String get helpTables =>
      'Dans Structure, créez des tables et des colonnes. Types : texte, entier, décimal exact (montants), oui/non, date, heure, date-heure, JSON, fichier, référence vers une autre table. Une référence crée une relation ; choisissez ce qui se passe à la suppression (bloquer, cascade, vider).';

  @override
  String get helpTablesTitle => 'Tables et relations';

  @override
  String get helpWhat =>
      'ANATECH DATABASE stocke vos données sur votre appareil, dans un dossier portable .afdb (base, fichiers, sauvegardes). Il fonctionne sans Internet et sans compte cloud.';

  @override
  String get helpWhatTitle => 'Qu\'est-ce qu\'ANATECH ?';

  @override
  String get history => 'Historique';

  @override
  String get identifierRules => 'Lettres, chiffres et _ ; commence par une lettre';

  @override
  String get ignore => 'Ignorer';

  @override
  String get import => 'Importer';

  @override
  String get importChanges => 'Importer des modifications';

  @override
  String get importData => 'Importer des données';

  @override
  String get importExport => 'Import / Export';

  @override
  String get importFile => 'Ajouter un fichier';

  @override
  String importFrom(String file) {
    return 'Importer $file';
  }

  @override
  String get importHelp =>
      'Excel (.xlsx), CSV ou JSON. Vous verrez un aperçu, ferez la correspondance des colonnes et pourrez simuler l\'import avant de le lancer.';

  @override
  String get importReport => 'Rapport d\'import';

  @override
  String importSummary(int total, int inserted, int updated, int skipped, int invalid) {
    return '$total ligne(s) lue(s)\n$inserted insérée(s) · $updated mise(s) à jour · $skipped doublon(s) ignoré(s) · $invalid invalide(s)';
  }

  @override
  String get importTransactional =>
      'L\'import est tout-ou-rien : s\'il échoue ou est interrompu, la base reste inchangée.';

  @override
  String get importing => 'Import…';

  @override
  String get importingFile => 'Copie et vérification du fichier…';

  @override
  String get includeMedia => 'Inclure les fichiers (images, documents…)';

  @override
  String get indexName => 'Nom de l\'index';

  @override
  String get indexes => 'Index';

  @override
  String get insideContainerWarning =>
      'Dans le dossier de la base : enregistrez aussi une copie ailleurs';

  @override
  String get installLicense => 'Installer un fichier de licence';

  @override
  String get integrity => 'Intégrité';

  @override
  String get integrityOk => 'Aucun problème détecté';

  @override
  String get integrityProblems => 'Problèmes détectés';

  @override
  String get interval => 'Intervalle';

  @override
  String get invalidJson => 'JSON invalide';

  @override
  String get invalidNumber => 'nombre invalide';

  @override
  String get invalidValue => 'Valeur invalide';

  @override
  String get ipAddress => 'Adresse IP';

  @override
  String get keepLast => 'Conserver les dernières';

  @override
  String get keepLocal => 'Garder la mienne';

  @override
  String get keyChangeWarning =>
      'La base est réécrite et vérifiée avant de remplacer l\'ancien fichier. Faites d\'abord une sauvegarde. Une clé perdue ne peut pas être récupérée.';

  @override
  String get keyColumnsHelp => 'Colonnes qui identifient un doublon :';

  @override
  String get keyLossWarning =>
      'Si vous perdez cette clé, personne (pas même AFRICA DIGITAL FACTORY) ne pourra récupérer les données.';

  @override
  String get keyTooShort => 'La clé doit contenir au moins 8 caractères';

  @override
  String get keysDiffer => 'Les deux clés sont différentes';

  @override
  String lanListening(int port) {
    return 'En attente d\'un appareil sur le port $port';
  }

  @override
  String get lanWarning =>
      'Donnez le code uniquement à la personne en face de vous. Les échanges sont chiffrés avec ce code. Arrêtez quand c\'est terminé.';

  @override
  String get language => 'Langue';

  @override
  String lastBackup(String date) {
    return 'Dernière sauvegarde : $date';
  }

  @override
  String lastOpened(String date) {
    return 'Ouverte le $date';
  }

  @override
  String lastSync(String date) {
    return 'Dernière synchronisation : $date';
  }

  @override
  String get license => 'Licence';

  @override
  String get licenseId => 'Numéro de licence';

  @override
  String licenseInstalled(String edition) {
    return 'Licence installée : $edition';
  }

  @override
  String get licensee => 'Titulaire';

  @override
  String get light => 'Clair';

  @override
  String lineN(int line) {
    return 'Ligne $line';
  }

  @override
  String get localValue => 'Cet appareil';

  @override
  String get location => 'Emplacement';

  @override
  String loggedInAs(String user, String role) {
    return 'Connecté en tant que $user ($role)';
  }

  @override
  String get login => 'Se connecter';

  @override
  String loginTo(String name) {
    return 'Connexion à $name';
  }

  @override
  String get logout => 'Se déconnecter';

  @override
  String get manageLicense => 'Gérer la licence';

  @override
  String get manyToMany => 'Liaison plusieurs-à-plusieurs';

  @override
  String get mapping => 'Correspondance des colonnes';

  @override
  String get maxDevices => 'Appareils autorisés';

  @override
  String mediaExported(int n, String path) {
    return '$n fichier(s) exporté(s) vers $path';
  }

  @override
  String get mergeAdditive => 'Cumuler les variations (stock, compteurs)';

  @override
  String get mergeDefault => 'Politique de la table';

  @override
  String get mergeHelp => 'Que faire quand deux appareils modifient cette valeur';

  @override
  String get mergeLww => 'La modification la plus récente l\'emporte';

  @override
  String get mergeManual => 'Me demander (conflit)';

  @override
  String get mergeStrategy => 'Fusion en synchronisation';

  @override
  String missingAt(String path) {
    return 'Introuvable à $path';
  }

  @override
  String missingFiles(int n) {
    return '$n fichier(s) manquant(s)';
  }

  @override
  String moreErrors(int more) {
    return '… et $more autre(s)';
  }

  @override
  String get nameRequired => 'Un nom est requis';

  @override
  String get needTwoTables => 'Créez d\'abord au moins deux tables';

  @override
  String get never => 'Jamais';

  @override
  String get newDatabase => 'Nouvelle base';

  @override
  String get newKey => 'Nouvelle clé';

  @override
  String get newPassword => 'Nouveau mot de passe';

  @override
  String get newTable => 'Nouvelle table';

  @override
  String get noBackupYet => 'Aucune sauvegarde';

  @override
  String get noFile => 'Aucun fichier';

  @override
  String get noFiles => 'Aucun fichier pour l\'instant';

  @override
  String get noIndexes => 'Aucun index personnalisé';

  @override
  String get noNotifications => 'Aucune notification';

  @override
  String get noPeers => 'Aucun appareil synchronisé pour l\'instant';

  @override
  String get noRecent => 'Aucune base récente. Créez-en une pour commencer.';

  @override
  String get noTables => 'Aucune table pour l\'instant';

  @override
  String get noUsers => 'Aucun utilisateur : quiconque peut ouvrir cette base a un accès complet.';

  @override
  String get noVerificationKey =>
      'Cette version ne contient pas de clé de vérification de licence : les licences ne peuvent pas être installées. L\'édition Community s\'applique.';

  @override
  String get none => 'Aucun';

  @override
  String get notAContainer => 'Choisissez un dossier dont le nom se termine par .afdb';

  @override
  String get notEncryptedInfo =>
      'La base n\'est pas chiffrée : quiconque copie le dossier peut la lire.';

  @override
  String get notLoggedIn => 'Non connecté';

  @override
  String get notVerified => 'non vérifiée';

  @override
  String get note => 'Note';

  @override
  String get notifications => 'Notifications';

  @override
  String get ok => 'OK';

  @override
  String get onDelete => 'Quand l\'enregistrement référencé est supprimé';

  @override
  String get onDeleteCascade => 'Supprimer aussi ces enregistrements';

  @override
  String get onDeleteRestrict => 'Bloquer la suppression';

  @override
  String get onDeleteSetNull => 'Vider la référence';

  @override
  String get onInvalidRows => 'Lignes invalides';

  @override
  String get open => 'Ouvrir';

  @override
  String get openAndroidHint =>
      'Sur Android, les bases sont listées ci-dessous. Pour en apporter une d\'ailleurs, restaurez sa sauvegarde (.afdbpack).';

  @override
  String openConflicts(int n) {
    return '$n conflit(s) en attente de décision';
  }

  @override
  String get openDatabase => 'Ouvrir…';

  @override
  String get opening => 'Ouverture…';

  @override
  String orphanBlobs(int n) {
    return '$n fichier(s) orphelin(s)';
  }

  @override
  String get otherDatabases => 'Autres bases du dossier';

  @override
  String get otherValue => 'Autre valeur';

  @override
  String pageOf(int page, int pages) {
    return 'Page $page / $pages';
  }

  @override
  String get pairingCode => 'Code d\'appairage';

  @override
  String get password => 'Mot de passe';

  @override
  String get passwordTooShort => 'Au moins 8 caractères';

  @override
  String get passwordsDiffer => 'Les mots de passe sont différents';

  @override
  String peersCount(int n) {
    return '$n appareil(s) connu(s)';
  }

  @override
  String get policyFieldMerge => 'Fusion champ par champ (recommandé)';

  @override
  String get policyLww => 'La modification la plus récente l\'emporte';

  @override
  String get policyManual => 'Toujours demander (argent, contrats)';

  @override
  String get port => 'Port';

  @override
  String preview(int n) {
    return 'Aperçu ($n lignes lues)';
  }

  @override
  String get reading => 'Lecture du fichier…';

  @override
  String get receiveOnLan => 'Attendre un appareil';

  @override
  String get recentDatabases => 'Bases récentes';

  @override
  String get records => 'Données';

  @override
  String recordsTotal(int n) {
    return '$n enregistrement(s)';
  }

  @override
  String get reencrypting => 'Réécriture de la base…';

  @override
  String get referencesTable => 'Table référencée';

  @override
  String get rememberKey => 'Mémoriser la clé sur cet appareil';

  @override
  String get rememberKeyHint =>
      'Stockée dans le stockage sécurisé du système, jamais dans un fichier';

  @override
  String get remoteValue => 'Autre appareil';

  @override
  String get removeEncryption => 'Retirer le chiffrement';

  @override
  String get removeLicense => 'Retirer la licence';

  @override
  String get removeLicenseHelp =>
      'Les fonctions premium s\'arrêtent. Vos données ne sont pas touchées.';

  @override
  String get rename => 'Renommer';

  @override
  String get renameTable => 'Renommer la table';

  @override
  String get required => 'Obligatoire';

  @override
  String get resetDefault => 'Revenir au dossier par défaut';

  @override
  String get resolve => 'Résoudre';

  @override
  String get resolveConflict => 'Résoudre le conflit';

  @override
  String get restoreAs => 'Restaurer comme nouvelle base';

  @override
  String get restoreAsNew => 'Restaurer comme nouvelle base';

  @override
  String get restoreBackup => 'Restaurer une sauvegarde';

  @override
  String restoredTo(String path) {
    return 'Restaurée dans $path';
  }

  @override
  String get restoring => 'Vérification et restauration…';

  @override
  String get role => 'Rôle';

  @override
  String get rows => 'Lignes';

  @override
  String rowsCount(int n) {
    return '$n ligne(s)';
  }

  @override
  String get save => 'Enregistrer';

  @override
  String get saveCopy => 'Enregistrer une copie…';

  @override
  String get saved => 'Enregistré';

  @override
  String get search => 'Rechercher';

  @override
  String get security => 'Sécurité';

  @override
  String get selectTable => 'Sélectionnez une table';

  @override
  String get settings => 'Paramètres';

  @override
  String get sheet => 'Feuille';

  @override
  String get simulate => 'Simuler';

  @override
  String get simulating => 'Simulation (rien n\'est enregistré)…';

  @override
  String get size => 'Taille';

  @override
  String get status => 'Statut';

  @override
  String get stop => 'Arrêter';

  @override
  String get storage => 'Stockage';

  @override
  String storedBytes(String size) {
    return '$size stockés';
  }

  @override
  String get sync => 'Synchronisation';

  @override
  String get syncByFile => 'Par fichier (clé USB, dossier partagé, messagerie)';

  @override
  String get syncDisabled => 'Suivi des modifications désactivé';

  @override
  String get syncEnabled => 'Suivi des modifications activé';

  @override
  String get syncHelp =>
      'Optionnel. Fonctionne sans Internet. Chaque modification a un identifiant unique : importer deux fois le même fichier ne change rien.';

  @override
  String get syncLan => 'Réseau local (Wi-Fi)';

  @override
  String get syncReport => 'Rapport de synchronisation';

  @override
  String syncSummary(int received, int applied, int known, int conflicts, int files, int sent) {
    return '$received reçue(s) · $applied appliquée(s) · $known déjà connue(s)\n$conflicts conflit(s) · $files fichier(s) reçu(s) · $sent envoyée(s)';
  }

  @override
  String get syncWithDevice => 'Synchroniser avec un appareil';

  @override
  String get syncing => 'Synchronisation…';

  @override
  String get system => 'Système';

  @override
  String get tableName => 'Nom de la table';

  @override
  String get tables => 'Tables';

  @override
  String get tagline => 'Vos données, sur vos appareils, sous votre contrôle.';

  @override
  String get takeRemote => 'Prendre l\'autre';

  @override
  String get targetTable => 'Table cible';

  @override
  String get theme => 'Thème';

  @override
  String get thisDevice => 'Cet appareil';

  @override
  String get trackChanges => 'Suivre les modifications pour la synchronisation';

  @override
  String get trackChangesHelp => 'Doit être activé avant les modifications à partager';

  @override
  String get type => 'Type';

  @override
  String get typeBlob => 'Binaire';

  @override
  String get typeBoolean => 'Oui / Non';

  @override
  String get typeDate => 'Date';

  @override
  String get typeDatetime => 'Date et heure';

  @override
  String get typeDecimal => 'Décimal exact';

  @override
  String get typeFile => 'Fichier';

  @override
  String get typeInteger => 'Entier';

  @override
  String get typeJson => 'JSON';

  @override
  String get typeReference => 'Référence / identifiant';

  @override
  String get typeText => 'Texte';

  @override
  String get typeTime => 'Heure';

  @override
  String get unique => 'Unique';

  @override
  String usedBy(int uses) {
    return 'utilisé par $uses';
  }

  @override
  String usedSpace(String size) {
    return 'Espace utilisé : $size';
  }

  @override
  String get username => 'Nom d\'utilisateur';

  @override
  String get usersAndRoles => 'Utilisateurs et rôles';

  @override
  String get verified => 'vérifiée';

  @override
  String get verify => 'Vérifier';

  @override
  String get verifyFiles => 'Vérifier les fichiers';

  @override
  String get verifying => 'Vérification…';

  @override
  String get viewData => 'Voir les données';

  @override
  String get withoutMedia => 'sans fichiers';

  @override
  String get thirdPartyLicenses => 'Licences des composants tiers';
}
