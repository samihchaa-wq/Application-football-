import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/network/connectivity_service.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';

/// Statistiques ouvertes sans réseau : la demande au serveur reste en
/// attente, et l'écran restait vide sans rien dire. Ces aides affichent
/// « Hors ligne » à la place, puis relancent la lecture au retour du réseau.
const statisticsOfflineTitle = 'Hors ligne';
const statisticsOfflineMessage =
    'Pas de connexion internet. Les statistiques s’afficheront dès le '
    'retour du réseau.';

/// Vrai seulement quand l'appareil se sait hors ligne (inconnu = en ligne).
bool watchStatisticsOffline(WidgetRef ref) =>
    ref.watch(onlineStatusProvider).valueOrNull == false;

/// Relit [provider] quand le réseau revient. À appeler dans `build`.
void refreshStatisticsWhenOnline(
    WidgetRef ref, ProviderBase<Object?> provider) {
  ref.listen<AsyncValue<bool>>(onlineStatusProvider, (previous, next) {
    if (previous?.valueOrNull == false && next.valueOrNull == true) {
      ref.invalidate(provider);
    }
  });
}

/// Nouveau design : la lecture en cours, ou la panne et son bouton.
Widget statistiquesAbsentesNuit(
  AsyncValue<Object?> lecture,
  bool horsLigne,
  Future<void> Function() relit,
) =>
    horsLigne || lecture.hasError
        ? NuitSeule(
            icone: horsLigne ? NuitIcones.wifiOff : NuitIcones.alerte,
            titre: 'Statistiques indisponibles',
            texte: horsLigne
                ? 'Pas de connexion. Vérifie ton réseau, puis réessaie.'
                : humanizeError(lecture.error!),
            bouton: NuitBouton.noir(
              'Réessayer',
              occupe: !horsLigne && lecture.isLoading,
              // La panne reste affichée si la lecture échoue encore.
              onTap: () => relit().ignore(),
            ),
          )
        : const NuitSeule.attend();
