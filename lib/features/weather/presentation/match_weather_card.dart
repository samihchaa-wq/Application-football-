import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/weather/data/match_weather_repository.dart';
import 'package:petit_filet/features/weather/domain/match_weather.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class MatchWeatherCard extends ConsumerWidget {
  const MatchWeatherCard({
    required this.matchId,
    required this.kickoffAt,
    required this.plannedDurationMinutes,
    this.now,
    super.key,
  });

  final String matchId;
  final DateTime kickoffAt;
  final int plannedDurationMinutes;

  /// Injection uniquement utile aux tests : en production l'heure du club sert
  /// seulement à décider si la carte J-6 doit être visible. Le serveur reste la
  /// source de vérité pour les appels météo et leur cadence.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = now ?? ServerClock.now();
    final opensAt = matchFeaturesOpenAt(kickoffAt);
    if (current.isBefore(opensAt) || !current.isBefore(kickoffAt)) {
      return const SizedBox.shrink();
    }

    final weather = ref.watch(matchWeatherProvider(matchId)).valueOrNull;
    if (weather == null || !weather.forecastFor.isAtSameMomentAs(kickoffAt)) {
      return const SizedBox.shrink();
    }

    if (NouveauDesign.actif) return _MeteoNuit(weather);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: _WeatherBody(weather: weather),
    );
  }
}

class _WeatherBody extends StatelessWidget {
  const _WeatherBody({required this.weather});

  final MatchWeather weather;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final rain = weather.precipitationProbability;
    final wind = weather.windSpeed;
    final humidity = weather.humidity;
    final gusts = weather.windGusts;
    final hasMetrics =
        rain != null || wind != null || humidity != null || gusts != null;
    final divider = Divider(
      height: 1,
      thickness: 1,
      color: AppTheme.outline.withValues(alpha: .3),
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.surface.withValues(alpha: .82),
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(
          color: AppTheme.primaryBright.withValues(alpha: .28),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 11, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.primary.withValues(alpha: .16),
                  ),
                  child: Icon(
                    _weatherIcon(weather.weatherCode),
                    color: AppTheme.primaryBright,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Météo au coup d’envoi',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            divider,
            const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    flex: 5,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _weatherIcon(weather.weatherCode),
                          color: AppTheme.textPrimary,
                          size: 46,
                        ),
                        const SizedBox(width: 10),
                        if (weather.temperature case final temperature?)
                          Flexible(
                            child: Text(
                              '${_number(temperature)}°C',
                              maxLines: 1,
                              style: theme.textTheme.headlineMedium?.copyWith(
                                color: AppTheme.textPrimary,
                                fontWeight: FontWeight.w400,
                                height: 1,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  VerticalDivider(
                    width: 24,
                    thickness: 1,
                    color: AppTheme.outline.withValues(alpha: .3),
                  ),
                  Expanded(
                    flex: 5,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _weatherLabel(weather.weatherCode),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppTheme.primaryBright,
                            fontSize: 17,
                            fontWeight: FontWeight.w400,
                            height: 1.15,
                          ),
                        ),
                        if (weather.apparentTemperature
                            case final apparent?) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Ressenti ${_number(apparent)}°C',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (hasMetrics) ...[
              const SizedBox(height: 10),
              divider,
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Column(
                        children: [
                          if (rain != null)
                            _Metric(
                              icon: Icons.water_drop_outlined,
                              label: 'Pluie',
                              value: '$rain %',
                            ),
                          if (humidity != null)
                            _Metric(
                              icon: Icons.opacity_outlined,
                              label: 'Humidité',
                              value: '$humidity %',
                            ),
                        ],
                      ),
                    ),
                    VerticalDivider(
                      width: 24,
                      thickness: 1,
                      color: AppTheme.outline.withValues(alpha: .3),
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          if (wind != null)
                            _Metric(
                              icon: Icons.air_outlined,
                              label: 'Vent',
                              value: '${_number(wind)} km/h',
                            ),
                          if (gusts != null)
                            _Metric(
                              icon: Icons.speed_outlined,
                              label: 'Rafales',
                              value: '${_number(gusts)} km/h',
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// La météo dans le nouveau design : les mêmes chiffres, à la même place.
class _MeteoNuit extends StatelessWidget {
  const _MeteoNuit(this.weather);

  final MatchWeather weather;

  @override
  Widget build(BuildContext context) {
    final mesures = [
      if (weather.precipitationProbability case final v?)
        (NuitIcones.goutte, 'Pluie', '$v %'),
      if (weather.windSpeed case final v?)
        (NuitIcones.vent, 'Vent', '${_number(v)} km/h'),
      if (weather.humidity case final v?)
        (NuitIcones.humidite, 'Humidité', '$v %'),
      if (weather.windGusts case final v?)
        (NuitIcones.rafales, 'Rafales', '${_number(v)} km/h'),
    ];
    // Texte agrandi : une mesure par ligne.
    final seule = MediaQuery.textScalerOf(context).scale(1) > 1.35 &&
        MediaQuery.sizeOf(context).width < 500;
    final n = seule ? 1 : 2;
    Widget deux(List<Widget> cases) => seule
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cases,
          )
        : Row(
            spacing: 28,
            children: [
              for (final c in cases) Expanded(child: c),
              if (cases.length < n) const Spacer(),
            ],
          );
    return NuitBulle(
      titre: 'Météo au coup d’envoi',
      teinte: NuitTeinte.ciel,
      interieur: const EdgeInsets.fromLTRB(14, 9, 14, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          deux([
            Row(
              spacing: 10,
              children: [
                Icon(
                  _icone(weather.weatherCode),
                  size: 42,
                  color: NuitCouleurs.encre,
                ),
                if (weather.temperature case final t?)
                  Text('${_number(t)}°C', style: NuitTexte.grand),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _weatherLabel(weather.weatherCode),
                  style: NuitTexte.texte,
                ),
                if (weather.apparentTemperature case final t?)
                  Text(
                    'Ressenti ${_number(t)}°C',
                    style: NuitTexte.texte.enGris,
                  ),
              ],
            ),
          ]),
          const SizedBox(height: 8),
          for (var i = 0; i < mesures.length; i += n)
            deux([
              for (final (icone, nom, valeur) in mesures.skip(i).take(n))
                Container(
                  constraints: const BoxConstraints(minHeight: 32),
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: NuitCouleurs.trait)),
                  ),
                  child: Row(
                    spacing: 7,
                    children: [
                      Icon(icone, size: 19, color: NuitCouleurs.gris),
                      Expanded(child: Text(nom, style: NuitTexte.texte.enGris)),
                      Text(valeur, style: NuitTexte.texte),
                    ],
                  ),
                ),
            ]),
        ],
      ),
    );
  }

  /// Trois dessins dans la maquette (nuage, éclaircie, pluie). Les autres
  /// temps gardent le leur.
  static IconData _icone(int? code) => switch (code) {
        1 || 2 => NuitIcones.cielEclaircie,
        null || 3 => NuitIcones.cielNuage,
        final c when _isRain(c) => NuitIcones.cielPluie,
        _ => _weatherIcon(code),
      };
}

class _Metric extends StatelessWidget {
  const _Metric({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppTheme.primaryBright),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  const TextStyle(color: AppTheme.textSecondary, fontSize: 15),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            value,
            maxLines: 1,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

IconData _weatherIcon(int? code) {
  if (code == null) return Icons.cloud_outlined;
  if (code == 0 || code == 1) return Icons.wb_sunny_outlined;
  if (code == 2 || code == 3) return Icons.cloud_outlined;
  if (code == 45 || code == 48) return Icons.foggy;
  if (_isRain(code)) return Icons.grain_outlined;
  if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
    return Icons.ac_unit_outlined;
  }
  if (code >= 95) return Icons.thunderstorm_outlined;
  return Icons.cloud_outlined;
}

String _weatherLabel(int? code) {
  if (code == null) return 'Prévisions disponibles';
  if (code == 0) return 'Ciel dégagé';
  if (code == 1) return 'Peu nuageux';
  if (code == 2) return 'Partiellement nuageux';
  if (code == 3) return 'Couvert';
  if (code == 45 || code == 48) return 'Brouillard';
  if (code >= 51 && code <= 57) return 'Bruine';
  if (code >= 61 && code <= 67) return 'Pluie';
  if (code >= 71 && code <= 77) return 'Neige';
  if (code >= 80 && code <= 82) return 'Averses';
  if (code == 85 || code == 86) return 'Averses de neige';
  if (code >= 95) return 'Orage';
  return 'Conditions variables';
}

bool _isRain(int code) =>
    (code >= 51 && code <= 67) || (code >= 80 && code <= 82);

String _number(double value) {
  final rounded = value.roundToDouble();
  if ((value - rounded).abs() < .05) return rounded.toInt().toString();
  return value.toStringAsFixed(1).replaceAll('.', ',');
}
