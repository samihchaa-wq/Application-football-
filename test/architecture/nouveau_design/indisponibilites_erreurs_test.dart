// Les photos d'aujourd'hui : Indisponibilité (joueur, responsable) et les pages d'erreur.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/app/router/not_found_page.dart';
import 'package:petit_filet/core/widgets/connection_lost_banner.dart';
import 'package:petit_filet/core/widgets/incident_error_view.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/club/presentation/club_suspended_page.dart';
import 'package:petit_filet/features/unavailability/data/player_unavailability_repository.dart';
import 'package:petit_filet/features/unavailability/domain/player_unavailability.dart';
import 'package:petit_filet/features/unavailability/presentation/unavailability_page.dart';

import 'photo_outils.dart';

class _Depot implements PlayerUnavailabilityRepository {
  _Depot({this.moi = const [], this.club = const [], this.panne = false});
  final List<PlayerUnavailability> moi, club;
  final bool panne;
  @override
  Future<List<PlayerUnavailability>> fetchMine() async =>
      panne ? throw TimeoutException('réseau') : moi;
  @override
  Future<List<PlayerUnavailability>> fetchAll() async => club;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

PlayerUnavailability _p(String id, DateTime du, DateTime au,
        {String? raison, bool passe = false, bool ici = false, String? nom}) =>
    PlayerUnavailability(
      id: id,
      startsOn: du,
      endsOn: au,
      reason: raison,
      createdAt: DateTime(2026, 11, 2, 12),
      isPast: passe,
      isCurrent: ici,
      profileId: nom == null ? null : 'p$id',
      displayName: nom,
    );

final _moi = [
  _p('a', DateTime(2026, 12, 21), DateTime(2026, 12, 27),
      raison: 'Vacances en famille', ici: true),
  _p('b', DateTime(2027, 2, 13), DateTime(2027, 2, 20), raison: 'Ski'),
  _p('c', DateTime(2026, 11, 14), DateTime(2026, 11, 14), passe: true),
];
final _club = [
  _p('d', DateTime(2026, 12, 21), DateTime(2026, 12, 27),
      raison: 'Vacances en famille', ici: true, nom: 'Karim Benali'),
  _p('e', DateTime(2026, 12, 19), DateTime(2027, 1, 3),
      ici: true, nom: 'Maximilien de la Roche-Vauvert'),
  _p('f', DateTime(2027, 1, 16), DateTime(2027, 1, 16),
      raison: 'Mariage de ma sœur', nom: 'Hugo Lefort'),
];

/// Sans page derrière : pas de flèche de retour, comme dans l'appli.
Widget _seule(Widget page) => Navigator(
    onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => page));

void main() {
  photographie('indisponibilites', (t) async {
    telephone(t);
    Future<void> pose(_Depot d,
        {bool admin = false, bool coupe = false}) async {
      const page = UnavailabilityPage();
      await t.pumpWidget(appli(
        coupe
            ? Column(children: [
                ConnectionLostBanner(onRetry: () async => false),
                const Expanded(child: page),
              ])
            : page,
        onglet: 0,
        reglages: [
          playerUnavailabilityRepositoryProvider.overrideWithValue(d),
          isAdminViewProvider.overrideWithValue(admin),
        ],
      ));
      await attends(t);
    }

    await pose(_Depot(moi: _moi));
    await photo(t, 'indispo');
    await t.tap(find.text('Annuler').first);
    await attends(t);
    await photo(t, 'indispo-annuler');
    await pose(_Depot());
    await photo(t, 'indispo-vide');
    await t.tap(find.text('Déclarer une indisponibilité'));
    await attends(t);
    await photo(t, 'indispo-form');
    await t.tap((nouveau
            ? find.byIcon(NuitIcones.calendarMonth)
            : find.byIcon(Icons.calendar_today_outlined))
        .at(nouveau ? 1 : 0));
    await attends(t);
    await photo(t, 'indispo-date');
    await pose(_Depot(panne: true));
    await photo(t, 'indispo-panne');
    await pose(_Depot(moi: _moi, club: _club), admin: true);
    await t.tap(find.text('Équipe'));
    await attends(t);
    await photo(t, 'indispo-equipe');
    await pose(_Depot(moi: _moi, club: const []), admin: true);
    await t.tap(find.text('Équipe'));
    await attends(t);
    await photo(t, 'indispo-equipe-vide');
    await pose(_Depot(moi: _moi), coupe: true);
    await photo(t, 'hors-ligne');
  });

  photographie('erreurs', (t) async {
    telephone(t);
    await t.pumpWidget(appli(_seule(const NotFoundPage())));
    await attends(t);
    await photo(t, 'introuvable');
    for (final (nom, admin, impaye) in [
      ('suspendu-joueur', false, true),
      ('suspendu-admin', true, true),
      ('suspendu-ferme', false, false),
    ]) {
      await t.pumpWidget(appli(_seule(const ClubSuspendedPage()), reglages: [
        isRealAdminProvider.overrideWithValue(admin),
        myClubAccessProvider.overrideWith(
            (ref) async => ClubAccess(suspended: true, unpaid: impaye)),
      ]));
      await attends(t);
      await photo(t, nom);
    }
    await t.pumpWidget(appli(const IncidentErrorView(
      title: 'Une erreur est survenue',
      message: 'Cette partie de l’application est momentanément indisponible.',
      incidentReference: 'PF-7K2M9Q',
    )));
    await attends(t);
    await photo(t, 'incident');
  });
}
