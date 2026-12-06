import 'dart:io';

import 'package:anatech_examples/hr.dart';
import 'package:anatech_examples/real_estate.dart';
import 'package:anatech_examples/shop.dart';
import 'package:anatech_sdk/anatech_sdk.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory dir;
  late Anatech anatech;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('anatech_ex_');
    anatech = await Anatech.initialize(AnatechConfig(dataDirectory: p.join(dir.path, 'app')));
    addTearDown(() async {
      await anatech.closeAll();
      dir.deleteSync(recursive: true);
    });
  });

  test('shop: atomic sale, stock refusal, exact totals, backup', () async {
    final shop = await ShopApp.setup(anatech);
    final riz = await shop.addProduct('RIZ25', 'Riz 25 kg', 17500, 10);
    final huile = await shop.addProduct('HUI5', 'Huile 5 L', 6250, 2);
    final client = await shop.db.insert('clients', {'nom': 'Awa', 'telephone': '70112233'});
    final sale = await shop.sell(client.id, {riz.id: 3, huile.id: 1});
    expect(sale['total'], '58750');
    expect((await shop.db.get('produits', riz.id))!['stock'], 7);
    // Selling more than stock rolls back the whole sale.
    await expectLater(shop.sell(null, {riz.id: 1, huile.id: 5}), throwsA(isA<AnatechException>()));
    expect((await shop.db.get('produits', riz.id))!['stock'], 7);
    expect(await shop.db.count('ventes'), 1);
    expect((await shop.lowStock(5)).single.id, huile.id);
    final b = await shop.db.backup(p.join(dir.path, 'bk'));
    expect(b.verified, isTrue);
  });

  test('real estate: title deed file, unique payment per month, rent status', () async {
    final app = await RealEstateApp.setup(anatech);
    final owner = await app.db.insert('proprietaires', {'nom': 'M. Ouedraogo'});
    final deedPath = p.join(dir.path, 'titre.pdf');
    File(deedPath).writeAsStringSync('%PDF-1.4\n% titre foncier de test\n');
    final deed = await app.db.importFile(deedPath);
    final bien = await app.db.insert('biens', {
      'reference': 'OUA-001',
      'type': 'villa',
      'ville': 'Ouagadougou',
      'quartier': 'Ouaga 2000',
      'loyer_mensuel': 250000,
      'proprietaire': owner.id,
      'titre_foncier': deed.id,
      'caracteristiques': {'chambres': 4, 'piscine': false},
    });
    await expectLater(
      app.db.insert('biens', {
        'reference': 'X',
        'type': 'chateau',
        'ville': 'A',
        'proprietaire': owner.id,
      }),
      throwsA(isA<AnatechException>()),
    );
    final loc = await app.db.insert('locataires', {'nom': 'Fatou'});
    final bail = await app.db.insert('baux', {
      'bien': bien.id,
      'locataire': loc.id,
      'debut': '2026-01-01',
      'loyer': 250000,
    });
    expect(await app.rentStatus(bail.id, '2026-01'), 'impayé');
    await app.db.insert('paiements', {
      'bail': bail.id,
      'mois': '2026-01',
      'montant': 250000,
      'date_paiement': '2026-01-05',
    });
    expect(await app.rentStatus(bail.id, '2026-01'), 'payé');
    await expectLater(
      app.db.insert('paiements', {
        'bail': bail.id,
        'mois': '2026-01',
        'montant': 1,
        'date_paiement': '2026-01-06',
      }),
      throwsA(isA<AnatechException>()),
    );
    // A lease with payments cannot be deleted (RESTRICT).
    await expectLater(app.db.delete('baux', bail.id), throwsA(isA<AnatechException>()));
    expect((await app.propertiesIn('Ouagadougou')).single['reference'], 'OUA-001');
  });

  test('hr: import staff from CSV, roles, payroll export to xlsx', () async {
    final hr = await HrApp.setup(anatech);
    final csv = p.join(dir.path, 'personnel.csv');
    File(csv).writeAsStringSync(
      'Matricule;Nom;Prénom;Date d\'embauche\n'
      'E001;Traoré;Moussa;2021-03-01\n'
      'E002;Kaboré;Aïcha;2022-09-15\n'
      ';SansMatricule;X;2020-01-01\n',
    );
    final report = await hr.importStaff(csv);
    expect(report.inserted, 2);
    expect(report.errors, hasLength(1));
    final e1 = (await hr.db.query(
      'employes',
      Query(where: [Filter.eq('matricule', 'E001')]),
    )).records.single;
    await hr.db.insert('salaires', {
      'employe': e1.id,
      'mois': '2026-11',
      'brut': 450000,
      'net': 382500,
    });
    final out = p.join(dir.path, 'paie.xlsx');
    final r = await hr.exportPayroll('2026-11', out);
    expect(r.rows, 1);
    final reader = XlsxReader.open(out);
    expect(reader.sheets, isNotEmpty);
    reader.close();

    await hr.db.access.addUser('chef', 'chef-pass-1', 'manager');
    await hr.db.login('chef', 'chef-pass-1');
    expect(await hr.db.count('employes'), 2);
    await expectLater(hr.db.query('salaires'), throwsA(isA<AnatechException>()));
  });
}
