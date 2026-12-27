import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/match_live/presentation/widgets/match_live_notification_bell.dart';
import 'package:petit_filet/features/notifications/presentation/notification_history_view.dart';
import 'package:petit_filet/features/preferences/data/preferences_repository.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Écran ouvert par la cloche de l'en-tête : l'historique des notifications
/// reçues. Leurs réglages sont dans Paramètres.
class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // Le nouvel écran porte son propre en-tête (la corbeille en dépend).
    if (NouveauDesign.actif) return const NotificationHistoryView();
    return Scaffold(
      appBar: PfAppBar(title: const Text('Notifications')),
      body: const NotificationHistoryView(),
    );
  }
}

/// Écran des réglages de notifications, ouvert depuis Paramètres.
class NotificationSettingsPage extends StatelessWidget {
  const NotificationSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return const NotificationSettingsView();
    return Scaffold(
      appBar: PfAppBar(title: const Text('Notifications')),
      body: const NotificationSettingsView(),
    );
  }
}

/// Réglages des notifications (écran Paramètres → Notifications).
class NotificationSettingsView extends ConsumerWidget {
  const NotificationSettingsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> relit() async {
      ref
        ..invalidate(pushStatusProvider)
        ..invalidate(appPreferencesProvider)
        ..invalidate(adminAvailabilityChangeNotificationProvider);
      await Future.wait([
        ref.read(pushStatusProvider.future),
        ref.read(appPreferencesProvider.future),
      ]);
      if (ref.read(isAdminViewProvider)) {
        await ref.read(adminAvailabilityChangeNotificationProvider.future);
      }
    }

    if (NouveauDesign.actif) {
      return NuitPage(
        titre: 'Notifications',
        surTire: relit,
        enfants: const [
          // Une pause du club passe avant tout le reste.
          _AdminResumeNotificationsCard(),
          _EssentialNotificationsCard(),
          _OptionalNotificationsCard(),
          _NotificationActionsRow(),
        ],
      );
    }
    return RefreshIndicator(
      onRefresh: relit,
      // Même taille de texte partout : celle des lignes de la liste des
      // notifications essentielles.
      child: ListTileTheme(
        data: ListTileThemeData(
          titleTextStyle: Theme.of(context).textTheme.bodyMedium,
        ),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: const [
            _EssentialNotificationsCard(),
            SizedBox(height: 12),
            _OptionalNotificationsCard(),
            _NotificationActionsRow(),
            _AdminResumeNotificationsCard(),
          ],
        ),
      ),
    );
  }
}

/// Ce que cet appareil peut recevoir, d'après la cloche du haut.
enum _DeviceReception { unknown, receives, switchedOff, unavailable }

/// Les réglages ci-dessous valent pour le compte, mais rien n'arrive sur un
/// appareil désabonné ou qui ne sait pas recevoir de notifications. Les
/// laisser verts ferait croire le contraire.
final _deviceReceptionProvider = Provider.autoDispose<_DeviceReception>((ref) {
  final statusAsync = ref.watch(pushStatusProvider);
  if (statusAsync.hasError) return _DeviceReception.unavailable;
  final status = statusAsync.valueOrNull;
  if (status == null) return _DeviceReception.unknown;
  if (!status.supported) return _DeviceReception.unavailable;
  return status.subscribed
      ? _DeviceReception.receives
      : _DeviceReception.switchedOff;
});

class _OptionalNotificationsCard extends ConsumerWidget {
  const _OptionalNotificationsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferencesAsync = ref.watch(appPreferencesProvider);
    // Une fonctionnalité coupée par le club n'envoie plus rien : sa cloche
    // disparaît aussi.
    final predictionsEnabled =
        ref.watch(clubModuleEnabledProvider(ClubModule.predictions));
    final motmEnabled =
        ref.watch(clubModuleEnabledProvider(ClubModule.manOfTheMatch));
    final badgesEnabled =
        ref.watch(clubModuleEnabledProvider(ClubModule.badges));
    // Un appareil qui ne sait pas recevoir est déjà signalé par l'encadré du
    // haut : seules les cloches passent en gris ici.
    final deviceNote =
        ref.watch(_deviceReceptionProvider) == _DeviceReception.switchedOff
            ? 'Coupées sur cet appareil'
            : null;

    if (NouveauDesign.actif) {
      const marge = EdgeInsets.fromLTRB(14, 14, 14, 16);
      return NuitBulle(
        titre: 'À ton choix',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ref.watch(_deviceReceptionProvider)
                case _DeviceReception.switchedOff ||
                    _DeviceReception.unavailable) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
                child: Text(
                  'Coupées sur cet appareil. Tes choix sont gardés.',
                  style: NuitTexte.texte.enGris,
                ),
              ),
            ],
            preferencesAsync.when(
              skipLoadingOnRefresh: true,
              loading: () => const Padding(
                padding: marge,
                child: Center(child: PfProgressIndicator()),
              ),
              error: (_, __) => Padding(
                padding: marge,
                child: Text(
                  'Impossible de charger tes préférences.',
                  style: NuitTexte.texte.enGris,
                ),
              ),
              data: (p) => NuitLignes([
                if (predictionsEnabled)
                  _BellToggleTile(
                    title: 'Rappel pronostic',
                    value: p.predictionNotifications,
                    onChanged: (v) => _update(
                      context,
                      ref,
                      p.copyWith(predictionNotifications: v),
                    ),
                  ),
                if (motmEnabled)
                  _BellToggleTile(
                    title: 'Vote de l’Homme du match',
                    value: p.motmVoteNotifications,
                    onChanged: (v) => _update(
                      context,
                      ref,
                      p.copyWith(motmVoteNotifications: v),
                    ),
                  ),
                _BellToggleTile(
                  title: 'Composition en ligne',
                  value: p.compositionNotifications,
                  onChanged: (v) => _update(
                    context,
                    ref,
                    p.copyWith(compositionNotifications: v),
                  ),
                ),
                if (badgesEnabled)
                  _BellToggleTile(
                    title: 'Badge débloqué',
                    value: p.badgeNotifications,
                    onChanged: (v) => _updateBadges(context, ref, v),
                  ),
              ]),
            ),
            if (ref.watch(isAdminViewProvider)) ...[
              const Divider(height: 1),
              const _AdminAvailabilityNotificationTile(),
            ],
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        // Mêmes marges que l'encadré du haut : les cloches s'alignent.
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (deviceNote != null)
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 4),
                child: Text(
                  deviceNote,
                  style: TextStyle(color: AppTheme.textFaint),
                ),
              ),
            preferencesAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(child: PfProgressIndicator()),
              ),
              error: (_, __) => const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Impossible de charger tes préférences.'),
              ),
              data: (preferences) => Column(
                children: [
                  if (predictionsEnabled)
                    _BellToggleTile(
                      title: 'Rappel pronostic',
                      value: preferences.predictionNotifications,
                      onChanged: (value) => _update(
                        context,
                        ref,
                        preferences.copyWith(predictionNotifications: value),
                      ),
                    ),
                  if (motmEnabled)
                    _BellToggleTile(
                      title: 'Vote de l’Homme du match',
                      value: preferences.motmVoteNotifications,
                      onChanged: (value) => _update(
                        context,
                        ref,
                        preferences.copyWith(motmVoteNotifications: value),
                      ),
                    ),
                  _BellToggleTile(
                    title: 'Composition en ligne',
                    value: preferences.compositionNotifications,
                    onChanged: (value) => _update(
                      context,
                      ref,
                      preferences.copyWith(compositionNotifications: value),
                    ),
                  ),
                  if (badgesEnabled)
                    _BellToggleTile(
                      title: 'Badge débloqué',
                      value: preferences.badgeNotifications,
                      onChanged: (value) => _updateBadges(context, ref, value),
                    ),
                ],
              ),
            ),
            // Réglage réservé aux administrateurs : invisible pour les autres.
            const _AdminAvailabilityNotificationTile(),
          ],
        ),
      ),
    );
  }

  Future<void> _update(
    BuildContext context,
    WidgetRef ref,
    AppPreferences preferences,
  ) async {
    try {
      await ref.read(preferencesRepositoryProvider).update(preferences);
      ref.invalidate(appPreferencesProvider);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d’enregistrer ce réglage.')),
        );
      }
    }
  }

  Future<void> _updateBadges(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    try {
      await ref
          .read(preferencesRepositoryProvider)
          .updateBadgeNotifications(enabled);
      ref.invalidate(appPreferencesProvider);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d’enregistrer ce réglage.')),
        );
      }
    }
  }
}

/// Une notification réglable : son nom et une cloche, verte quand elle est
/// activée, grise sinon — comme celle des notifications essentielles. Quand
/// cet appareil ne reçoit rien, la cloche est grise et inactive : le réglage
/// du compte est conservé et réapparaît dès que l'appareil est réabonné.
class _BellToggleTile extends ConsumerStatefulWidget {
  const _BellToggleTile({
    required this.title,
    required this.value,
    required this.onChanged,
    this.pourAdmins = false,
  });

  final String title;
  final bool value;
  final bool pourAdmins;

  /// `null` désactive la cloche.
  final Future<void> Function(bool value)? onChanged;

  @override
  ConsumerState<_BellToggleTile> createState() => _BellToggleTileState();
}

class _BellToggleTileState extends ConsumerState<_BellToggleTile> {
  bool _busy = false;

  Future<void> _toggle() async {
    setState(() => _busy = true);
    try {
      await widget.onChanged!(!widget.value);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reception = ref.watch(_deviceReceptionProvider);
    final deviceOff = reception == _DeviceReception.switchedOff ||
        reception == _DeviceReception.unavailable;
    final onChanged = deviceOff ? null : widget.onChanged;
    final active = widget.value && !deviceOff;
    if (NouveauDesign.actif) {
      return NuitInterrupteur(
        texte: widget.title,
        dit: widget.pourAdmins ? 'Seulement pour les admins' : null,
        marge: NuitMesures.marge,
        valeur: active,
        occupe: _busy,
        onChange: onChanged == null ? null : (_) => _toggle(),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(widget.title)),
          SizedBox.square(
            dimension: 40,
            child: NotificationBellButton(
              active: active,
              busy: _busy,
              onPressed: onChanged == null ? null : _toggle,
              label: deviceOff
                  ? '«\u00A0${widget.title}\u00A0» : coupée sur cet appareil'
                  : active
                      ? 'Désactiver «\u00A0${widget.title}\u00A0»'
                      : 'Activer «\u00A0${widget.title}\u00A0»',
            ),
          ),
        ],
      ),
    );
  }
}

final adminAvailabilityChangeNotificationProvider =
    FutureProvider.autoDispose<bool>((ref) async {
  final response = await ref.read(supabaseClientProvider).rpc('get_my_profile');
  if (response is! Map) return true;
  final profile = Map<String, dynamic>.from(response);
  return profile['notify_admin_availability_change'] != false;
});

class _AdminAvailabilityNotificationTile extends ConsumerStatefulWidget {
  const _AdminAvailabilityNotificationTile();

  @override
  ConsumerState<_AdminAvailabilityNotificationTile> createState() =>
      _AdminAvailabilityNotificationTileState();
}

class _AdminAvailabilityNotificationTileState
    extends ConsumerState<_AdminAvailabilityNotificationTile> {
  bool _updating = false;

  Future<void> _toggle(bool enabled) async {
    setState(() => _updating = true);
    var message = enabled
        ? 'Notification de changement de disponibilité activée.'
        : 'Notification de changement de disponibilité désactivée.';
    try {
      final result = await ref.read(supabaseClientProvider).rpc(
        'update_my_admin_availability_notification',
        params: {'p_enabled': enabled},
      );
      if (result != true) {
        throw StateError('Preference not saved');
      }
      ref.invalidate(adminAvailabilityChangeNotificationProvider);
    } catch (_) {
      message = 'Impossible d’enregistrer ce réglage.';
    }
    if (!mounted) return;
    setState(() => _updating = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAdminViewProvider)) return const SizedBox.shrink();
    final preferenceAsync =
        ref.watch(adminAvailabilityChangeNotificationProvider);

    return preferenceAsync.when(
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: PfProgressIndicator()),
      ),
      error: (_, __) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('Impossible de charger le réglage administrateur.'),
      ),
      data: (enabled) => _BellToggleTile(
        title: 'Changement de disponibilité d’un joueur',
        pourAdmins: true,
        value: enabled,
        onChanged: _updating ? null : _toggle,
      ),
    );
  }
}

class _NotificationActionsRow extends ConsumerWidget {
  const _NotificationActionsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAdmin = ref.watch(isAdminViewProvider);

    if (NouveauDesign.actif) {
      return NuitBulle(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isAdmin) ...[
              NuitLigne(
                icone: NuitIcones.annonce,
                nom: 'Envoyer une notification',
                onTap: () => context.push('/admin/notification'),
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(
                horizontal: NuitMesures.marge,
                vertical: 10,
              ),
              child: _TestPushButton(),
            ),
          ],
        ),
      );
    }
    // Test = 1/3 de la largeur, « Envoyer une notification » = 2/3.
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          const Expanded(flex: 1, child: _TestPushButton()),
          if (isAdmin) ...[
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: OutlinedButton(
                onPressed: () => context.push('/admin/notification'),
                child: const Text(
                  'Envoyer une notification',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TestPushButton extends ConsumerStatefulWidget {
  const _TestPushButton();

  @override
  ConsumerState<_TestPushButton> createState() => _TestPushButtonState();
}

class _TestPushButtonState extends ConsumerState<_TestPushButton> {
  bool _sending = false;

  Future<void> _send() async {
    setState(() => _sending = true);
    var message = 'Test envoyé — regarde tes notifications.';
    try {
      final result = await ref
          .read(supabaseClientProvider)
          .rpc('send_test_push_kind', params: {'p_kind': 'test'});
      final data = result is Map ? Map<String, dynamic>.from(result) : null;
      if (data != null && data['sent'] != true) {
        message = switch (data['reason']?.toString()) {
          'no_subscription' =>
            'Aucun appareil abonné : active les notifications sur cet appareil.',
          'notifications_paused' =>
            'Les notifications du club sont en pause : rien n’a été envoyé.',
          'not_configured' => 'Les notifications push ne sont pas configurées.',
          'rate_limited' =>
            'Trop de tests rapprochés : réessaie dans quelques minutes.',
          _ => 'Impossible d’envoyer le test.',
        };
      }
    } catch (_) {
      message = 'Impossible d’envoyer le test.';
    }
    if (!mounted) return;
    setState(() => _sending = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      final coupe = switch (ref.watch(_deviceReceptionProvider)) {
        _DeviceReception.switchedOff || _DeviceReception.unavailable => true,
        _ => false,
      };
      return NuitBouton.noir(
        'M’envoyer un test',
        occupe: _sending,
        onTap: coupe ? null : _send,
      );
    }
    return OutlinedButton(
      onPressed: _sending ? null : _send,
      child: _sending
          ? const SizedBox(
              width: 18,
              height: 18,
              child: PfProgressIndicator(strokeWidth: 2),
            )
          : const Text('Test'),
    );
  }
}

/// Conserve une porte de sortie pour un club dont les notifications étaient
/// déjà en pause, sans réintroduire la commande permettant de tout couper.
final notificationsPausedProvider =
    FutureProvider.autoDispose<bool>((ref) async {
  final response = await ref
      .read(supabaseClientProvider)
      .rpc('admin_get_notifications_paused');
  final data = Map<String, dynamic>.from(response as Map);
  final flag = Map<String, dynamic>.from(
    data['notifications_paused'] as Map? ?? const {},
  );
  return flag['enabled'] == true;
});

final setNotificationsPausedProvider =
    Provider<Future<void> Function(bool)>((ref) => (enabled) async {
          await ref.read(supabaseClientProvider).rpc(
            'admin_set_notifications_paused',
            params: {'p_enabled': enabled},
          );
        });

/// Ce que la pause fait perdre aux membres, affiché tant qu'elle dure.
const _pausedConsequence =
    'Pendant la pause, rien n’est envoyé et rien n’est rangé dans '
    'l’historique des membres : ils ne retrouveront pas ces messages '
    'après la réactivation.';

class _AdminResumeNotificationsCard extends ConsumerStatefulWidget {
  const _AdminResumeNotificationsCard();

  @override
  ConsumerState<_AdminResumeNotificationsCard> createState() =>
      _AdminResumeNotificationsCardState();
}

class _AdminResumeNotificationsCardState
    extends ConsumerState<_AdminResumeNotificationsCard> {
  bool _busy = false;

  Future<void> _resume() async {
    setState(() => _busy = true);
    try {
      await ref.read(setNotificationsPausedProvider)(false);
      ref.invalidate(notificationsPausedProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notifications du club réactivées.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Impossible de réactiver les notifications.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ref.watch(isAdminViewProvider)) return const SizedBox.shrink();
    final paused = ref.watch(notificationsPausedProvider).valueOrNull;
    if (paused != true) return const SizedBox.shrink();
    if (NouveauDesign.actif) {
      return NuitBulle(
        titre: 'Notifications du club',
        teinte: NuitTeinte.or,
        interieur: NuitBulle.dans,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Elles sont en pause. Rien n’est envoyé ni gardé dans '
              'l’historique : les membres ne retrouveront pas ces messages '
              'après.',
              key: const Key('notifications-paused-consequence'),
              style: NuitTexte.texte.enGris,
            ),
            const SizedBox(height: 14),
            NuitBouton.rouge(
              'Réactiver les notifications du club',
              occupe: _busy,
              onTap: _resume,
            ),
          ],
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Les notifications du club sont en pause.'),
            const SizedBox(height: 4),
            // Le serveur n'envoie rien ET ne range rien dans l'historique
            // pendant la pause : sans ce rappel, l'admin croyait les
            // messages simplement retardés.
            Text(
              _pausedConsequence,
              key: const Key('notifications-paused-consequence'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppTheme.textSecondary,
                  ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _resume,
              child: const Text('Réactiver les notifications du club'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Encadré unique : état des notifications sur cet appareil (cloche) et
/// liste des notifications essentielles, toujours envoyées.
class _EssentialNotificationsCard extends ConsumerStatefulWidget {
  const _EssentialNotificationsCard();

  @override
  ConsumerState<_EssentialNotificationsCard> createState() =>
      _EssentialNotificationsCardState();
}

class _EssentialNotificationsCardState
    extends ConsumerState<_EssentialNotificationsCard> {
  bool _busy = false;

  /// Nouveau design : pourquoi l'activation n'a pas marché, sous
  /// l'interrupteur.
  String? _faute;

  Future<void> _toggle(bool currentlySubscribed) async {
    // L'abonnement prend une à deux secondes : l'écran a pu être quitté, et le
    // bandeau « Notifications désactivées » doit quand même suivre.
    final container = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _busy = true;
      _faute = null;
    });
    String message;
    var bloque = false;
    if (currentlySubscribed) {
      message = 'Notifications désactivées sur cet appareil.';
      try {
        await ref.read(pushSubscriptionsRepositoryProvider).disable();
        // Choix du joueur : le bandeau du haut ne doit pas le contredire.
        await writePushOptOut(true);
      } catch (_) {
        message = 'Impossible de désactiver les notifications.';
      }
    } else {
      message = 'Notifications activées sur cet appareil.';
      try {
        final enabled =
            await ref.read(pushSubscriptionsRepositoryProvider).enable();
        if (!enabled) {
          bloque = true;
          message = 'Notifications bloquées sur ce téléphone : autorise-les '
              'dans ses réglages, puis réessaie.';
        }
      } catch (_) {
        message = 'Impossible d’activer les notifications.';
      }
    }
    container.invalidate(pushStatusProvider);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (NouveauDesign.actif && bloque) _faute = message;
    });
    if (_faute != null) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final statusAsync = ref.watch(pushStatusProvider);
    final status = statusAsync.valueOrNull;
    final supported = status?.supported ?? false;
    final subscribed = supported && status!.subscribed;
    final unavailable = statusAsync.hasError || (status != null && !supported);

    if (NouveauDesign.actif) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NuitBulle(
            titre: 'Sur cet appareil',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NuitInterrupteur(
                  texte: 'Recevoir les notifications',
                  dit: unavailable
                      ? 'Indisponibles sur cet appareil'
                      : status == null || subscribed
                          ? null
                          : 'Rien ne sonne ici. Tu retrouves tout dans '
                              'l’historique.',
                  marge: NuitMesures.marge,
                  valeur: subscribed,
                  occupe: _busy || statusAsync.isLoading,
                  onChange: supported ? (_) => _toggle(subscribed) : null,
                ),
                if (_faute != null)
                  Semantics(
                    liveRegion: true,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      child: Text(
                        _faute!,
                        style:
                            NuitTexte.petit.copyWith(color: NuitCouleurs.perdu),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          NuitBulle(
            titre: 'Toujours envoyées',
            // Rien à régler ici : une simple liste, plus serrée.
            child: Column(
              children: [
                for (final (icone, nom) in const [
                  (NuitIcones.calendarMonth, 'Ouverture des disponibilités'),
                  (
                    NuitIcones.groupe,
                    'Passage en convoqué ou en liste d’attente'
                  ),
                  (NuitIcones.horaire, 'Match annulé, reporté ou modifié'),
                ])
                  Container(
                    constraints: const BoxConstraints(minHeight: 46),
                    padding: const EdgeInsets.symmetric(
                      horizontal: NuitMesures.marge,
                      vertical: 5,
                    ),
                    child: Row(
                      children: [
                        Icon(icone, color: NuitCouleurs.gris),
                        const SizedBox(width: 12),
                        Expanded(child: Text(nom, style: NuitTexte.texte)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 4, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Notifications essentielles',
                    style: TextStyle(color: AppTheme.textPrimary),
                  ),
                ),
                SizedBox.square(
                  dimension: 40,
                  child: NotificationBellButton(
                    active: subscribed,
                    busy: _busy || statusAsync.isLoading,
                    onPressed: supported ? () => _toggle(subscribed) : null,
                    label: subscribed
                        ? 'Désactiver les notifications sur cet appareil'
                        : 'Activer les notifications sur cet appareil',
                  ),
                ),
              ],
            ),
            if (unavailable)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Indisponibles sur cet appareil',
                  style: TextStyle(color: AppTheme.textFaint),
                ),
              ),
            const SizedBox(height: 4),
            for (final title in const [
              'Ouverture des disponibilités',
              'Passage en convoqué ou en liste d’attente',
              'Match annulé, reporté ou modifié',
            ])
              Padding(
                padding: const EdgeInsets.only(top: 6, right: 12),
                child: Text(title),
              ),
          ],
        ),
      ),
    );
  }
}
