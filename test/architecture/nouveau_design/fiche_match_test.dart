// La fiche d'un match à venir, onglet Info, avec les données de la maquette
// (docs/refonte/valides/2-fiche-match.html).
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/weather/domain/match_weather.dart';

import 'accueil_outils.dart';
import 'photo_outils.dart';

DateTime _le(int annee, int mois, int jour, [int h = 0, int min = 0]) =>
    ClubTime.fromWallClock(DateTime(annee, mois, jour, h, min));

const _longAdresse =
    'Complexe sportif intercommunal de la Vallée-du-Lavoir, terrain '
    'synthétique numéro 2, 1250 avenue de la République, 99123 '
    'Saint-Valbrume-en-Montcornu';

MatchEncounter _contre(int nous, int eux, DateTime quand) => MatchEncounter(
      ownScore: nous,
      opponentScore: eux,
      date: quand,
      id: '$quand',
    );

void main() {
  setUp(
    () => ClubKits.setFromJson([
      const ClubKit(
        slot: JerseyOption.france,
        label: 'Domicile',
        body: Color(0xFFE01B36),
        trim: Color(0xFFFFFFFF),
        goalkeeperBody: Color(0xFFFFC21F),
        goalkeeperTrim: Color(0xFF1D2622),
        enabled: true,
      ).toJson(),
    ]),
  );
  tearDown(() => ClubKits.setFromJson(null));

  /// Le match de [quand], ouvert sur Info le [jour].
  Future<void> ouvre(
    WidgetTester t, {
    DateTime? jour,
    DateTime? quand,
    String autre = 'AS Montcornu',
    String adresse = tilleuls,
    int? journee = 12,
    bool repond = false,
    (DateTime, DateTime)? absence,
    List<MatchEncounter>? rencontres,
    String type = 'championnat',
    bool chezNous = true,
    bool Function()? coupe,
    MatchWeather? temps,
    DateTime? ouverture,
  }) async {
    final match = quand ?? _le(2027, 1, 10, 10);
    onEst(jour ?? _le(2027, 1, 5, 12));
    telephone(t);
    await t.pumpWidget(
      appli(
        const SizedBox(),
        reglages: reglagesAccueil(
          ListeDesMatchs([
            unMatch(
              'm12',
              match.difference(ServerClock.now()),
              autre,
              journee: journee,
              adresse: adresse,
              quand: match,
              chezNous: chezNous,
              type: type,
              rdv: ouverture == null
                  ? match.subtract(const Duration(minutes: 45))
                  : null,
              maillot: ouverture == null ? JerseyOption.france.id : null,
            ),
          ]),
          repond: repond,
          absence: absence,
          meteo: temps != null,
          temps: temps,
          ouvreDans: ouverture?.difference(ServerClock.now()) ??
              const Duration(days: -1),
          coupe: coupe,
          rencontres: rencontres ??
              [
                _contre(3, 1, _le(2026, 9, 20)),
                _contre(4, 1, _le(2026, 3, 22)),
                _contre(0, 0, _le(2025, 10, 5)),
              ],
        ),
        routeur: pageDuMatch('m12', 'info'),
      ),
    );
    await attends(t);
  }

  photographie('Tu as répondu, ou pas encore', (t) async {
    for (final repond in [true, false]) {
      await ouvre(t, repond: repond);
      expect(find.text('09h15'), findsOneWidget);
      expect(find.text('Dernières rencontres'), findsOneWidget);
      await photo(t, repond ? 'fiche-info' : 'fiche-pas');
    }
  });

  photographie('L’adresse, puis le choix du GPS', (t) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await ouvre(t, repond: true);
      await t.tap(find.text(tilleuls));
      await t.pumpAndSettle();
      feuilleBoutons(t, 289);
      await photo(t, 'fiche-adresse');
      await t.tap(find.text('Choisir le GPS'));
      await t.pumpAndSettle();
      // Le choix remplace l'adresse : une seule feuille à la fois.
      expect(find.text('Adresse du match'), findsNothing);
      expect(find.text('Plans'), findsOneWidget);
      feuilleBoutons(t, 232);
      await photo(t, 'fiche-gps');
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  photographie('Avec la météo', (t) async {
    final match = _le(2027, 1, 10, 10);
    await ouvre(
      t,
      repond: true,
      temps: MatchWeather(
        matchId: 'm12',
        forecastFor: match,
        latitude: 0,
        longitude: 0,
        geocodedAddress: tilleuls,
        hourlyForecast: const [],
        fetchedAt: match,
        weatherCode: 2,
        temperature: 8,
        apparentTemperature: 6,
        precipitationProbability: 20,
        windSpeed: 14,
        humidity: 71,
        windGusts: 31,
      ),
    );
    // Rendez-vous, maillot et météo sur la même ligne ; texte agrandi, l'un
    // sous l'autre.
    final ligne = t.getTopLeft(find.text('Rendez-vous')).dy;
    final place = mesures(t) ? equals(ligne) : greaterThan(ligne);
    expect(t.getTopLeft(find.text('Maillot')).dy, place);
    expect(t.getTopLeft(find.text('Météo')).dy, place);
    expect(find.text('8°C'), findsOneWidget);
    expect(find.text('Vent'), findsNothing);
    await photo(t, 'fiche-meteo');
  });

  photographie('Match amical, encore loin', (t) async {
    await ouvre(
      t,
      quand: _le(2027, 2, 7, 15),
      autre: 'US Carvannes',
      adresse: moulin,
      journee: null,
      type: 'amical',
      chezNous: false,
      rencontres: const [],
      ouverture: _le(2027, 2, 1, 12),
    );
    // Il n'y a qu'Info : aucun onglet.
    expect(find.text('Effectif'), findsNothing);
    expect(
      find.text(
        'Les présences et les pronos ouvrent le 1er février à\u00A012h00',
      ),
      findsOneWidget,
    );
    await photo(t, 'fiche-loin');
  });

  photographie('Match entre nous, puis pas de réseau', (t) async {
    await ouvre(
      t,
      repond: true,
      type: 'entre_nous',
      journee: null,
      rencontres: const [],
    );
    expect(find.text('Match entre nous'), findsOneWidget);
    expect(find.text('Prono'), findsNothing);
    expect(find.textContaining('rencontre'), findsNothing);
    await photo(t, 'fiche-entre');

    await t.pumpWidget(const SizedBox());
    var coupe = true;
    await ouvre(t, repond: true, coupe: () => coupe);
    expect(find.text('Infos du match indisponibles.'), findsOneWidget);
    expect(find.text('Présent'), findsNothing);
    await photo(t, 'fiche-reseau');
    // Un seul bouton, et il relit tout.
    coupe = false;
    await t.tap(find.text('Réessayer'));
    await attends(t);
    expect(find.text('Dernières rencontres'), findsOneWidget);
    expect(find.text('Présent'), findsOneWidget);
  });

  photographie('Tu es indisponible', (t) async {
    await ouvre(t, absence: (DateTime(2027, 1, 8), DateTime(2027, 1, 14)));
    expect(find.text('Présent'), findsNothing);
    expect(
      find.textContaining('Tu es déclaré indisponible du 8 au 14 janvier'),
      findsOneWidget,
    );
    await photo(t, 'fiche-indispo');
  });

  photographie('Un quart d’heure avant, Live remplace Prono', (t) async {
    await ouvre(t, jour: _le(2027, 1, 10, 9, 50), repond: true);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('Prono'), findsNothing);
    expect(find.text('Présent'), findsNothing);
    await photo(t, 'fiche-quart');
  });

  photographie('Noms et adresse très longs', (t) async {
    ClubIdentity.set(
      name: 'Entente Sportive de Saint-Valbrume-en-Montcornu-lès-Carvannes',
      shortName: 'Valbrume',
    );
    await ouvre(
      t,
      jour: _le(2029, 9, 25, 12),
      quand: _le(2029, 9, 30, 10),
      autre: 'Association Sportive et Culturelle du Pont-Merlan-sur-Valbrume',
      adresse: _longAdresse,
      journee: 22,
      repond: true,
      rencontres: [
        _contre(3, 1, _le(2028, 9, 30)),
        _contre(1, 3, _le(2028, 3, 22)),
        _contre(0, 0, _le(2027, 11, 30)),
        _contre(5, 2, _le(2027, 2, 16)),
        _contre(10, 2, _le(2026, 9, 15)),
      ],
    );
    await photo(t, 'fiche-longs');
    await t.dragUntilVisible(
      find.text('10 – 2'),
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
    await t.pump(const Duration(seconds: 1));
    await photo(t, 'fiche-longs-bas');
  });
}
