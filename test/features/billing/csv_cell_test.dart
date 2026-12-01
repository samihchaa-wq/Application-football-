import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/billing/domain/invoice.dart';

void main() {
  test('une cellule qui ressemble à une formule est neutralisée', () {
    expect(csvCell('=1+1'), '"\'=1+1"');
    expect(csvCell('+33612345678'), '"\'+33612345678"');
    expect(csvCell('@SOMME(A1)'), '"\'@SOMME(A1)"');
    expect(csvCell('-cmd'), '"\'-cmd"');
  });

  test('un texte ordinaire et un montant négatif restent intacts', () {
    expect(csvCell('Club Test'), '"Club Test"');
    expect(csvCell('-12,00'), '"-12,00"');
    expect(csvCell('79,00'), '"79,00"');
  });

  test('les guillemets sont doublés', () {
    expect(csvCell('a"b'), '"a""b"');
  });
}
