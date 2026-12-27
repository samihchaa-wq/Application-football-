// Les photos d'aujourd'hui : l'administrateur envoie une notification.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:petit_filet/features/admin/presentation/admin_notification_page.dart';

import 'photo_outils.dart';

AdminProfileItem _p(String prenom, String nom, [String role = 'joueur']) =>
    AdminProfileItem(
      id: prenom,
      firstName: prenom,
      lastName: nom,
      surnom: '',
      username: prenom.toLowerCase(),
      passwordSet: true,
      role: role,
      status: 'active',
    );

/// Deux personnes sur trois n'ont pas activé les notifications.
class _Depot implements AdminRepository {
  @override
  Future<int> sendCustomNotification({
    required String title,
    required String body,
    required List<String> profileIds,
  }) async =>
      profileIds.length - 2;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  photographie('notifier', (t) async {
    telephone(t);
    await t
        .pumpWidget(appli(const AdminNotificationPage(), onglet: 0, reglages: [
      adminRepositoryProvider.overrideWithValue(_Depot()),
      adminDashboardProvider.overrideWith((ref) async => AdminDashboardData(
            profiles: [
              _p('Adam', 'Keller'),
              _p('Driss', 'Amrani'),
              _p('Franck', 'Morel', 'admin'),
              _p('Hugo', 'Lefort'),
              _p('Karim', 'Benali', 'admin'),
              _p('Lucas', 'Perrin'),
              _p('Maximilien', 'de la Roche-Vauvert'),
              _p('Théo', 'Marchand'),
              _p('Yanis', 'Costa'),
            ],
            seasons: const [],
            openSeasonId: null,
          )),
    ]));
    await attends(t);
    await photo(t, 'notifier');
    await t.enterText(find.byType(TextField).at(0), 'Repas du club');
    await t.enterText(find.byType(TextField).at(1),
        'Rendez-vous samedi à 19h au club-house. Dis-nous si tu viens.');
    await t.tap(find.text('Tout le monde'));
    await attends(t);
    await photo(t, 'notifier-rempli');
    await t.ensureVisible(find.byKey(const Key('notification-send')));
    await t.tap(find.byKey(const Key('notification-send')));
    await attends(t);
    await photo(t, 'notifier-question');
    if (!nouveau) return;
    question(t, 270);
    await t.tap(find.text('Annuler'));
    await attends(t);
    await t.enterText(
      find.byType(TextField).at(0),
      'Repas du club samedi soir : viens avec ta famille, tes amis et un '
      'dessert à partager',
    );
    await attends(t);
    await photo(t, 'notifier-trop-long');
    // Trop long : rien ne part, et la page dit pourquoi.
    await t.tap(find.byKey(const Key('notification-send')));
    await attends(t);
    expect(find.text('80 lettres au plus.'), findsOneWidget);
    await photo(t, 'notifier-refus');
    await t.enterText(find.byType(TextField).at(0), 'Repas du club');
    await t.ensureVisible(find.byKey(const Key('notification-select-none')));
    await t.tap(find.byKey(const Key('notification-select-none')));
    await attends(t);
    for (final qui in ['Hugo Lefort', 'Karim Benali']) {
      await t.ensureVisible(find.text(qui));
      await attends(t, 3);
      await t.tap(find.text(qui));
      await attends(t);
    }
    await photo(t, 'notifier-quelques-uns');
    expect(find.text('Envoyer à 2 personnes'), findsOneWidget);
    await t.ensureVisible(find.text('Adam Keller'));
    await t.tap(find.text('Adam Keller'));
    await attends(t);
    await t.tap(find.byKey(const Key('notification-send')));
    await attends(t);
    await t.tap(find.text('Envoyer'));
    await attends(t);
    expect(
      find.text(
        'Envoyé à 1 personne. 2 personnes n’ont pas activé les '
        'notifications\u00A0: elles liront le message dans l’appli.',
      ),
      findsOneWidget,
    );
    await photo(t, 'notifier-envoye');
  });
}
