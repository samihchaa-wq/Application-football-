import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/weather/data/match_weather_repository.dart';
import 'package:petit_filet/features/weather/domain/match_weather.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// La météo à montrer pour ce match, ou rien : avant J-6 à midi, après le coup
/// d'envoi, sans prévision, ou quand elle vise une ancienne heure.
///
/// [now] sert seulement aux tests. Le serveur reste la source de vérité pour
/// les appels météo et leur cadence.
MatchWeather? meteoAMontrer(
  WidgetRef ref, {
  required String matchId,
  required DateTime kickoffAt,
  DateTime? now,
}) {
  final current = now ?? ServerClock.now();
  if (current.isBefore(matchFeaturesOpenAt(kickoffAt)) ||
      !current.isBefore(kickoffAt)) {
    return null;
  }
  final weather = ref.watch(matchWeatherProvider(matchId)).valueOrNull;
  return weather != null && weather.forecastFor.isAtSameMomentAs(kickoffAt)
      ? weather
      : null;
}

/// Le temps au coup d'envoi : son dessin et la température, rien d'autre.
class MeteoCourte extends StatelessWidget {
  const MeteoCourte(this.weather, {super.key});

  final MatchWeather weather;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _icone(weather.weatherCode),
            size: 42,
            color: NuitCouleurs.encre,
            semanticLabel: _weatherLabel(weather.weatherCode),
          ),
          if (weather.temperature case final t?)
            Text('${_number(t)}°C', style: NuitTexte.grand),
        ],
      );

  /// Trois dessins dans la maquette (nuage, éclaircie, pluie). Les autres
  /// temps gardent le leur.
  static IconData _icone(int? code) => switch (code) {
        1 || 2 => NuitIcones.cielEclaircie,
        null || 3 => NuitIcones.cielNuage,
        final c when _isRain(c) => NuitIcones.cielPluie,
        _ => _weatherIcon(code),
      };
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
