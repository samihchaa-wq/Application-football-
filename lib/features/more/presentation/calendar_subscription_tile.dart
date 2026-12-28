import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'dart:async';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/providers/supabase_provider.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

/// Le jeton est créé ou réutilisé pour l'abonné authentifié. Le flux ICS
/// reste identique : déplacer l'accès ne change pas les abonnements existants.
/// Extrait dans un provider pour tester le parcours sans contacter Supabase.
final calendarSubscriptionLinkProvider = Provider<Future<Uri> Function()>(
  (ref) {
    return () async {
      final client = ref.read(supabaseClientProvider);
      return _calendarFeedUri(
        await client.rpc('get_or_create_calendar_subscription_token'),
      );
    };
  },
);

/// Remplace le jeton de l'abonné : l'ancien lien cesse aussitôt de
/// fonctionner (lien partagé par erreur, téléphone perdu).
final calendarSubscriptionRegenerateProvider = Provider<Future<Uri> Function()>(
  (ref) {
    return () async {
      final client = ref.read(supabaseClientProvider);
      return _calendarFeedUri(
        await client.rpc('regenerate_calendar_subscription_token'),
      );
    };
  },
);

Uri _calendarFeedUri(Object? rawToken) {
  final token = rawToken?.toString().trim() ?? '';
  if (token.isEmpty) {
    throw StateError('Le lien d’abonnement n’a pas pu être créé.');
  }
  return Uri.parse(
    '${AppConfig.supabaseUrl}/functions/v1/calendar-feed',
  ).replace(queryParameters: {'token': token});
}

/// Entrée permanente de « Mon compte » pour les joueurs comme les admins.
class CalendarSubscriptionTile extends ConsumerStatefulWidget {
  const CalendarSubscriptionTile({super.key});

  @override
  ConsumerState<CalendarSubscriptionTile> createState() =>
      _CalendarSubscriptionTileState();
}

class _CalendarSubscriptionTileState
    extends ConsumerState<CalendarSubscriptionTile> {
  bool _subscribing = false;

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) {
      return NuitLigne(
        key: const ValueKey('calendar-subscription-settings'),
        icone: NuitIcones.calendarMonth,
        nom: 'Synchroniser mon calendrier',
        occupe: _subscribing,
        onTap: _subscribeCurrentSeason,
      );
    }
    return ListTile(
      key: const ValueKey('calendar-subscription-settings'),
      title: const Text('Synchroniser mon calendrier'),
      trailing: _subscribing
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.chevron_right),
      onTap: _subscribing ? null : _subscribeCurrentSeason,
    );
  }

  /// Copie le lien ; un presse-papiers refusé ne doit jamais empêcher la
  /// suite (ouverture de l'abonnement, message).
  Future<bool> _copyCalendarLink(Uri uri) async {
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Lance [uri] tout de suite, sans rien attendre avant : appelé après un
  /// await, Safari sur iPhone ne voyait plus le geste de l'utilisateur et
  /// bloquait l'ouverture sans aucune erreur. Sur le web, [webWindowName]
  /// « _self » ouvre le lien dans la page en cours plutôt que dans une
  /// nouvelle fenêtre, que l'iPhone peut aussi bloquer en silence.
  void _launchNow(Uri uri, {String? webWindowName}) {
    final launch = kIsWeb
        ? launchUrl(uri, webOnlyWindowName: webWindowName)
        : launchUrl(uri, mode: LaunchMode.externalApplication);
    unawaited(launch.catchError((Object _) => false));
  }

  Uri _subscribePageUri(Uri httpsUri) {
    final base = AppConfig.publicAppUrl.endsWith('/')
        ? AppConfig.publicAppUrl
        : '${AppConfig.publicAppUrl}/';
    return Uri.parse(
      '${base}abonnement-calendrier.html'
      '#feed=${Uri.encodeComponent(httpsUri.toString())}',
    );
  }

  /// Message avec un bouton : depuis Flutter 3.38, un SnackBar doté d'une
  /// action reste affiché tant qu'on ne le ferme pas, et bloque les messages
  /// suivants. Il est donc rendu temporaire, avec une croix pour le fermer.
  void _showActionMessage(
    String message, {
    required String actionLabel,
    required VoidCallback onAction,
    Duration duration = const Duration(seconds: 8),
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        persist: false,
        showCloseIcon: true,
        content: Text(message),
        action: SnackBarAction(label: actionLabel, onPressed: onAction),
      ),
    );
  }

  void _openSubscribePage(Uri httpsUri) =>
      _launchNow(_subscribePageUri(httpsUri), webWindowName: '_self');

  Future<void> _openAppleCalendar(Uri httpsUri) async {
    // Le lien webcal ouvre l'abonnement ; le https, collé dans Safari,
    // proposait « Ajouter tous les événements », une copie unique qui ne se
    // met jamais à jour.
    final webcalUri = httpsUri.replace(scheme: 'webcal');
    // Dans la page en cours seulement sur les appareils Apple, qui savent
    // ouvrir un webcal : ailleurs (Firefox sans agenda associé), l'app serait
    // remplacée par une page d'erreur.
    final applePlatform = defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
    _launchNow(webcalUri, webWindowName: applePlatform ? '_self' : null);
    // La copie sert de filet : l'abonnement s'ouvre de lui-même, et la page
    // d'abonnement propose le lien si besoin.
    await _copyCalendarLink(webcalUri);
    if (!mounted) return;
    // Les étapes détaillées sont sur la page d'abonnement : le message n'a
    // plus à les répéter (il tenait sur 4 lignes pendant 20 secondes).
    _showActionMessage(
      'Pas de «\u00A0S’abonner\u00A0» dans Calendrier\u00A0? Ouvre la page d’abonnement.',
      actionLabel: 'Ouvrir',
      onAction: () => _openSubscribePage(httpsUri),
      duration: const Duration(seconds: 20),
    );
  }

  Future<void> _useGoogleCalendar(Uri httpsUri) async {
    final copied = await _copyCalendarLink(httpsUri);
    if (!mounted) return;
    // Google Agenda ne permet pas l'abonnement dans son appli : la page
    // d'abonnement explique la marche à suivre sur calendar.google.com.
    _showActionMessage(
      copied
          ? 'Lien copié. Google Agenda s’ajoute depuis un navigateur.'
          : 'Copie impossible. Ouvre la page d’abonnement pour copier le lien.',
      actionLabel: 'Ouvrir',
      onAction: () => _openSubscribePage(httpsUri),
    );
  }

  Future<void> _useOutlookCalendar(Uri httpsUri) async {
    // Outlook s'ouvre depuis le bouton du message, par un nouvel appui :
    // ouvert avant la copie, l'onglet Outlook prenait la main et le
    // navigateur refusait la copie ; ouvert après, Safari pouvait le bloquer.
    final copied = await _copyCalendarLink(httpsUri);
    if (!mounted) return;
    if (copied) {
      _showActionMessage(
        'Lien copié. Dans Outlook : Ajouter un calendrier > S’abonner à partir du web.',
        actionLabel: 'Outlook',
        onAction: () => _launchNow(
          Uri.parse('https://outlook.live.com/calendar/0/view/month'),
        ),
        duration: const Duration(seconds: 20),
      );
      return;
    }
    _showActionMessage(
      'Copie impossible. Ouvre la page d’abonnement pour copier le lien.',
      actionLabel: 'Ouvrir',
      onAction: () => _openSubscribePage(httpsUri),
    );
  }

  Future<void> _copyLink(Uri httpsUri) async {
    final copied = await _copyCalendarLink(httpsUri);
    if (!mounted) return;
    if (copied) return nuitMot(context, 'Lien du calendrier copié.');
    _showActionMessage(
      'Copie impossible sur cet appareil. La page d’abonnement affiche le lien.',
      actionLabel: 'Ouvrir',
      onAction: () => _openSubscribePage(httpsUri),
    );
  }

  Future<void> _nuitChoix(Uri httpsUri) async {
    final action = await nuitFeuille<Future<void> Function()>(
      context,
      titre: 'Synchroniser mon calendrier',
      contenu: (context) {
        Widget ligne(
          String nom,
          Future<void> Function() action,
          IconData icone, {
          String? dit,
        }) =>
            NuitLigne(
              nom: nom,
              dit: dit,
              iconeFin: icone,
              chevron: dit == null,
              onTap: () => Navigator.pop(context, action),
            );
        return NuitLignesFeuille([
          ligne(
            'Apple Calendrier',
            () => _openAppleCalendar(httpsUri),
            NuitIcones.suiv,
          ),
          ligne(
            'Google Agenda',
            () => _useGoogleCalendar(httpsUri),
            NuitIcones.copier,
          ),
          ligne(
            'Outlook',
            () => _useOutlookCalendar(httpsUri),
            NuitIcones.copier,
          ),
          ligne(
            'Copier le lien du calendrier',
            () => _copyLink(httpsUri),
            NuitIcones.copier,
          ),
          ligne(
            'Changer mon lien',
            _regenerateLink,
            NuitIcones.suiv,
            dit: 'L’ancien lien ne marchera plus.',
          ),
        ]);
      },
    );
    await action?.call();
  }

  Future<void> _showCalendarSubscriptionChoices(Uri httpsUri) async {
    if (NouveauDesign.actif) return _nuitChoix(httpsUri);
    await showModalBottomSheet<void>(
      context: context,
      // Au-dessus de la barre de navigation du bas, sinon elle masque la fin
      // de la liste.
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        Future<void> choose(Future<void> Function() action) async {
          Navigator.of(sheetContext).pop();
          await action();
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'S’abonner au calendrier',
                        style: Theme.of(sheetContext)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w400),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ListTile(
                  title: const Text('Apple Calendrier'),
                  trailing: const Icon(Icons.chevron_right_outlined),
                  onTap: () => choose(() => _openAppleCalendar(httpsUri)),
                ),
                ListTile(
                  title: const Text('Google Agenda'),
                  trailing: const Icon(Icons.content_copy_outlined),
                  onTap: () => choose(() => _useGoogleCalendar(httpsUri)),
                ),
                ListTile(
                  title: const Text('Outlook'),
                  trailing: const Icon(Icons.chevron_right_outlined),
                  onTap: () => choose(() => _useOutlookCalendar(httpsUri)),
                ),
                ListTile(
                  title: const Text('Copier le lien du calendrier'),
                  trailing: const Icon(Icons.content_copy_outlined),
                  onTap: () => choose(() async {
                    final copied = await _copyCalendarLink(httpsUri);
                    if (!mounted) return;
                    if (copied) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Lien du calendrier copié.'),
                        ),
                      );
                      return;
                    }
                    _showActionMessage(
                      'Copie impossible sur cet appareil. La page d’abonnement affiche le lien.',
                      actionLabel: 'Ouvrir',
                      onAction: () => _openSubscribePage(httpsUri),
                    );
                  }),
                ),
                const Divider(height: 24),
                ListTile(
                  key: const ValueKey('calendar-subscription-regenerate'),
                  title: const Text('Changer mon lien'),
                  subtitle: const Text(
                    'L’ancien lien ne marchera plus.',
                  ),
                  onTap: () => choose(_regenerateLink),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Le changement casse les abonnements déjà faits avec l'ancien lien et ne
  /// peut pas être annulé : il est confirmé avant, puis les choix d'agenda
  /// sont rouverts avec le nouveau lien pour se réabonner tout de suite.
  Future<void> _regenerateLink() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: const Text('Changer le lien du calendrier\u00A0?'),
        content: const Text(
          'L’ancien lien cessera de fonctionner. Il faudra t’abonner à '
          'nouveau dans ton agenda avec le nouveau lien.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const ValueKey('calendar-subscription-regenerate-confirm'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Changer'),
          ),
        ],
      ),
    );
    // Fermeture sans choix (appui à côté, retour) : rien ne change.
    if (confirmed != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    Uri? httpsUri;
    try {
      httpsUri = await ref.read(calendarSubscriptionRegenerateProvider)();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(humanizeError(error))));
      return;
    }
    if (!mounted) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Nouveau lien créé. L’ancien ne fonctionne plus.'),
      ),
    );
    await _showCalendarSubscriptionChoices(httpsUri);
  }

  Future<void> _subscribeCurrentSeason() async {
    // Bloquer les appuis répétés pendant la récupération du jeton, puis
    // masquer le chargement AVANT d'afficher les choix du calendrier.
    // Un indicateur animé derrière la fenêtre empêcherait les tests UI
    // de se stabiliser et n'aurait plus d'utilité.
    if (_subscribing) return;
    setState(() => _subscribing = true);
    Uri? httpsUri;
    try {
      httpsUri = await ref.read(calendarSubscriptionLinkProvider)();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(humanizeError(error))));
      }
    } finally {
      if (mounted) setState(() => _subscribing = false);
    }

    if (!mounted || httpsUri == null) return;
    await _showCalendarSubscriptionChoices(httpsUri);
  }
}
