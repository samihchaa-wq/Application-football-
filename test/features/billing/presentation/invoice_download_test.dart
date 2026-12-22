import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/billing/domain/invoice.dart';
import 'package:petit_filet/features/billing/presentation/invoice_download.dart';
import 'package:petit_filet/features/platform/domain/platform_cash.dart';

Map<String, dynamic> _row({String status = 'issued', String? number}) => {
      'id': 'inv-1',
      'club_id': 'club-a',
      'status': status,
      'number': number,
      'issued_on': '2027-01-05',
      'amount_cents': 7900,
      'payment_method': 'virement',
      'received_on': '2027-01-04',
      'period_start': '2027-01-04',
      'period_end': '2028-01-04',
      'description': 'Abonnement annuel',
      'seller': {
        'name': 'Éditeur Test',
        'address': '1 rue du Test',
        'siret': '12345678900012',
        'email': 'contact@example.invalid',
      },
      'buyer_name': 'Association Test',
      'buyer_address': '2 place du Stade',
    };

/// Téléchargement des factures : le fichier proposé a le bon nom, le bon type
/// et le bon contenu ; une facture sans numéro ne devient jamais « définitive ».
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<({Uint8List bytes, String name, String mime})> saved;

  Future<void> save(Uint8List bytes, String name, String mime) async {
    saved.add((bytes: bytes, name: name, mime: mime));
  }

  setUp(() => saved = []);

  test('facture émise : PDF nommé d’après son numéro', () async {
    final invoice = Invoice.fromJson(_row(number: 'PF-2027-0001'));
    await downloadInvoicePdf(invoice, save: save);

    expect(saved, hasLength(1));
    expect(saved.single.name, 'facture-PF-2027-0001.pdf');
    expect(saved.single.mime, 'application/pdf');
    expect(String.fromCharCodes(saved.single.bytes.take(5)), '%PDF-');
  });

  test('facture sans numéro : brouillon, jamais un nom définitif', () async {
    for (final row in [
      _row(status: 'pending'),
      // Marquée « émise » mais sans numéro : toujours traitée en brouillon.
      _row(),
    ]) {
      final invoice = Invoice.fromJson(row);
      expect(invoice.isIssued, isFalse);
      await downloadInvoicePdf(invoice, save: save);
    }

    expect(saved, hasLength(2));
    for (final file in saved) {
      expect(file.name, 'facture-brouillon-2027-01-04.pdf');
      expect(String.fromCharCodes(file.bytes.take(5)), '%PDF-');
    }
  });

  test('livre des recettes : CSV UTF-8, factures émises seulement', () async {
    await downloadReceiptsBook([
      Invoice.fromJson(_row(number: 'PF-2027-0001')),
      Invoice.fromJson(_row(status: 'pending')),
    ], const [], save: save);

    expect(saved.single.name, 'livre-des-recettes.csv');
    expect(saved.single.mime, 'text/csv');
    final text = utf8.decode(saved.single.bytes);
    expect(text, contains('PF-2027-0001'));
    expect('PF-2027-'.allMatches(text), hasLength(1));
  });

  test('livre des recettes vide : seulement la ligne d’en-tête', () async {
    await downloadReceiptsBook(const [], const [], save: save);

    final lines = utf8.decode(saved.single.bytes).trim().split('\r\n');
    expect(lines, hasLength(1));
    expect(lines.single, contains('Numéro'));
  });

  test('avoir : PDF nommé d’après son numéro', () async {
    final note = CreditNote.fromJson({
      'id': 'r1',
      'number': 'AV-2027-0001',
      'issued_on': '2027-02-01',
      'refunded_on': '2027-02-01',
      'amount_cents': 2900,
      'method': 'carte',
      'reason': 'Geste commercial',
      'invoice_number': 'PF-2027-0001',
      'buyer_name': 'Association Test',
      'buyer_address': '2 place du Stade',
      'seller': _row()['seller'],
    });
    await downloadCreditNotePdf(note, save: save);

    expect(saved.single.name, 'avoir-AV-2027-0001.pdf');
    expect(saved.single.mime, 'application/pdf');
    expect(String.fromCharCodes(saved.single.bytes.take(5)), '%PDF-');
  });
}
