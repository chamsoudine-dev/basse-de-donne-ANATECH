// Runs the three integration examples in a temporary folder and prints
// what they did. Usage: dart run anatech_examples:demo [directory]
import 'dart:io';

import 'package:anatech_examples/shop.dart';
import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:path/path.dart' as p;

Future<void> main(List<String> args) async {
  final base = args.isNotEmpty
      ? args.first
      : Directory.systemTemp.createTempSync('anatech_demo_').path;
  final anatech = await Anatech.initialize(AnatechConfig(dataDirectory: p.join(base, 'app')));
  final shop = await ShopApp.setup(anatech);
  final riz = await shop.addProduct('RIZ25', 'Riz 25 kg', 17500, 10);
  final sale = await shop.sell(null, {riz.id: 2});
  stdout.writeln('Vente enregistrée : total ${sale['total']} FCFA');
  stdout.writeln('Stock restant : ${(await shop.db.get('produits', riz.id))!['stock']}');
  final export = await shop.db.exportDatabase(p.join(base, 'boutique.xlsx'), ExportFormat.xlsx);
  stdout.writeln('Export Excel : ${export.path} (${export.rows} lignes)');
  final b = await shop.db.backup(p.join(base, 'sauvegardes'));
  stdout.writeln('Sauvegarde vérifiée : ${b.path}');
  await anatech.closeAll();
  stdout.writeln('Base : ${shop.db.path}');
}
