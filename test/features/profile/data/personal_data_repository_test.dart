import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('résumé des coordonnées d’un membre', () {
    expect(describeContact(null), isNull);
    expect(describeContact(const PrivateDetails()), isNull);
    expect(
      describeContact(const PrivateDetails(phone: '0611223344')),
      '0611223344',
    );
  });

  test('lit la réponse du serveur', () {
    final details = PrivateDetails.fromJson({'phone': ' 0611 '});
    expect(details.phone, '0611');
  });
}
