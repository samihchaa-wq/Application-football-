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

void main() {
  photographie('notifier', (t) async {
    telephone(t);
    await t
        .pumpWidget(appli(const AdminNotificationPage(), onglet: 0, reglages: [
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
  });
}
