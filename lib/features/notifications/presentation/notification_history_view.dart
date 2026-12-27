import 'package:petit_filet/features/sports_management/presentation/widgets/match_availability_selector.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/notifications/data/notification_inbox_repository.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_composition_video.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/stadium_video.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Route de l'application ouverte par une notification, comme le ferait un
/// appui sur la notification du téléphone. Le serveur range des adresses
/// relatives (`matches/<id>/vote`, `matches?match=<id>`, `armoire`, `.`).
/// `null` : rien à ouvrir.
String? notificationRoute(String? url) {
  if (url == null) return null;
  var route = url.trim();
  if (route.startsWith('#')) route = route.substring(1);
  route = route.replaceFirst(RegExp(r'^/+'), '');
  if (route.isEmpty || route == '.') return '/matches';
  // Une adresse externe ou étrange ne mène nulle part.
  if (route.contains('://') || route.startsWith('.')) return null;
  return '/$route';
}

/// Historique des notifications reçues (onglet Historique). Ouvrir l'écran
/// marque tout comme lu ; les notifications qui ne l'étaient pas restent
/// mises en avant pendant cette visite.
class NotificationHistoryView extends ConsumerStatefulWidget {
  const NotificationHistoryView({super.key});

  @override
  ConsumerState<NotificationHistoryView> createState() =>
      _NotificationHistoryViewState();
}

class _NotificationHistoryViewState
    extends ConsumerState<NotificationHistoryView> {
  List<NotificationHistoryEntry>? _entries;
  Object? _error;
  bool _loading = false;
  final Set<int> _unreadAtOpen = {};

  /// Une ligne remise après un échec de suppression doit repartir d'un
  /// glissement neuf : sa clé change à chaque retour.
  final Map<int, int> _restored = {};

  /// Nouveau design : les corbeilles ne se montrent que pendant le ménage.
  bool _menage = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    final repository = ref.read(notificationInboxRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final entries = await repository.fetchHistory();
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _error = null;
        _unreadAtOpen.addAll([
          for (final entry in entries)
            if (entry.unread) entry.id,
        ]);
      });
      // Le joueur a l'historique sous les yeux : tout devient lu, la cloche
      // et la pastille de l'icône repartent de zéro.
      try {
        await repository.markAllRead();
      } catch (_) {
        // Au mieux : la prochaine ouverture réessaiera.
      }
      // Par le conteneur : l'écran a pu être quitté avant la réponse.
      container.invalidate(unreadNotificationCountProvider);
    } catch (error) {
      if (!mounted) return;
      final hadEntries = _entries != null;
      setState(() => _error = error);
      // Liste déjà affichée : l'échec de l'actualisation ne doit pas passer
      // inaperçu.
      if (hadEntries) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Actualisation impossible : ${humanizeError(error)}'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _delete(NotificationHistoryEntry entry) async {
    final entries = _entries;
    if (entries == null) return;
    final index = entries.indexWhere((item) => item.id == entry.id);
    if (index < 0) return;
    // La ligne quitte la liste tout de suite ; la suppression définitive
    // n'a lieu qu'une fois le message « Annuler » disparu.
    setState(() => _entries = [...entries]..removeAt(index));
    final repository = ref.read(notificationInboxRepositoryProvider);
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final reason = await messenger
        .showSnackBar(
          SnackBar(
            content: const Text('Notification supprimée'),
            duration: const Duration(seconds: 4),
            persist: false,
            action: SnackBarAction(label: 'Annuler', onPressed: () {}),
          ),
        )
        .closed;
    if (reason == SnackBarClosedReason.action) {
      _putBack(entry, index);
      return;
    }
    try {
      await repository.delete(entry.id);
      container.invalidate(unreadNotificationCountProvider);
    } catch (error) {
      if (!mounted) return;
      _putBack(entry, index);
      messenger.showSnackBar(SnackBar(content: Text(humanizeError(error))));
    }
  }

  void _putBack(NotificationHistoryEntry entry, int index) {
    if (!mounted) return;
    final current = _entries ?? [];
    setState(() {
      _restored[entry.id] = (_restored[entry.id] ?? 0) + 1;
      _entries = [...current]..insert(index.clamp(0, current.length), entry);
    });
  }

  Future<void> _deleteAll() async {
    final entries = _entries;
    if (entries == null || entries.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => PfDialogue(
        scrollable: true,
        title: const Text('Effacer toutes les notifications\u00A0?'),
        content: const Text(
          'Elles seront supprimées définitivement, sur tous tes appareils.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            key: const ValueKey('notification-clear-all-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Tout effacer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    // La liste se vide tout de suite, sans attendre le serveur.
    setState(() {
      _entries = const [];
      _menage = false;
    });
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await ref.read(notificationInboxRepositoryProvider).deleteAll();
      container.invalidate(unreadNotificationCountProvider);
    } catch (error) {
      if (!mounted) return;
      setState(() => _entries = entries);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(humanizeError(error))),
      );
    }
  }

  void _open(NotificationHistoryEntry entry) {
    final raw = notificationRoute(entry.url);
    if (raw == null) return;
    // Comme depuis le téléphone : la compo ouverte depuis sa notification
    // lance sa vidéo, que l'appui débloque sur iPhone.
    final route = markCompositionRouteFromNotification(raw);
    if (route != raw) primeStadiumVideo();
    // Le calendrier est la racine de l'application : on y retourne au lieu
    // d'en empiler une seconde copie.
    if (route == '/matches' || route.startsWith('/matches?')) {
      context.go(route);
    } else {
      context.push(route);
    }
  }

  Widget _nuit(List<NotificationHistoryEntry>? entries) {
    if (entries == null || entries.isEmpty) {
      return NuitPage(
        titre: 'Notifications',
        centre: true,
        surTire: _load,
        enfants: [
          if (entries == null && _error == null)
            const PfDelayedReveal(child: NuitSeule.attend())
          else if (entries == null)
            NuitSeule(
              icone: NuitIcones.sansReseau,
              titre: 'Historique indisponible',
              texte: humanizeError(_error!),
              bouton: NuitBouton.noir(
                'Réessayer',
                onTap: _load,
                occupe: _loading,
              ),
            )
          else
            const NuitSeule(
              icone: NuitIcones.notifications,
              titre: 'Aucune notification pour l’instant',
              texte: 'Les notifications du club arriveront ici.',
            ),
        ],
      );
    }
    Widget groupe(String titre, bool neuf) {
      final l = [
        for (final e in entries)
          if (_unreadAtOpen.contains(e.id) == neuf) e,
      ];
      if (l.isEmpty) return const SizedBox.shrink();
      return NuitBulle(
        titre: titre,
        child: NuitLignes([
          for (final e in l)
            _NuitMessage(
              key: ValueKey('notification-history-${e.id}'),
              entry: e,
              menage: _menage,
              onDelete: () => _delete(e),
              // Un mot du club ne mène nulle part : pas de flèche.
              onTap: const {null, '', '.'}.contains(e.url?.trim()) ||
                      notificationRoute(e.url) == null
                  ? null
                  : () => _open(e),
            ),
        ]),
      );
    }

    return PopScope(
      canPop: !_menage,
      onPopInvokedWithResult: (sorti, _) {
        if (!sorti) setState(() => _menage = false);
      },
      child: NuitPage(
        titre: 'Notifications',
        surTire: _load,
        surRetour: _menage ? () => setState(() => _menage = false) : null,
        actions: [
          if (!_menage)
            NuitIcone(
              NuitIcones.poubelle,
              nom: 'Supprimer des notifications',
              onTap: () => setState(() => _menage = true),
            ),
        ],
        bas: _menage
            ? NuitDuo(
                NuitBouton.noir(
                  'Effacer toutes',
                  key: const ValueKey('notification-clear-all'),
                  onTap: _deleteAll,
                ),
                NuitBouton.rouge(
                  'Terminé',
                  onTap: () => setState(() => _menage = false),
                ),
              )
            : null,
        enfants: [groupe('Nouvelles', true), groupe('Déjà lues', false)],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Une notification arrive pendant que l'écran est ouvert : elle s'affiche
    // et devient lue aussitôt.
    // Seule une hausse compte : un compteur resté au même nombre ne relance
    // rien, ce qui évite de recharger en boucle.
    ref.listen<AsyncValue<int>>(unreadNotificationCountProvider, (
      previous,
      next,
    ) {
      final before = previous?.valueOrNull ?? 0;
      if ((next.valueOrNull ?? 0) > before && !_loading) _load();
    });

    final entries = _entries;
    if (NouveauDesign.actif) return _nuit(entries);
    if (entries == null) {
      if (_error != null) {
        // Défile : très gros texte sur petit écran, « Réessayer » sortait.
        return SingleChildScrollView(
          child: _HistoryMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Historique indisponible',
            message: humanizeError(_error),
            onRetry: _load,
          ),
        );
      }
      return const Center(child: PfLoader.inline());
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: entries.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 48),
                _HistoryMessage(
                  icon: Icons.notifications_none_outlined,
                  title: 'Aucune notification pour l’instant',
                  message: 'Les notifications du club arriveront ici.',
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: entries.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      key: const ValueKey('notification-clear-all'),
                      onPressed: _deleteAll,
                      child: const Text('Effacer toutes'),
                    ),
                  );
                }
                final entry = entries[index - 1];
                return _HistoryTile(
                  key: ValueKey<String>(
                    'notification-history-${entry.id}-'
                    '${_restored[entry.id] ?? 0}',
                  ),
                  entry: entry,
                  highlighted: _unreadAtOpen.contains(entry.id),
                  onDismissed: () => _delete(entry),
                  onTap: notificationRoute(entry.url) == null
                      ? null
                      : () => _open(entry),
                );
              },
            ),
    );
  }
}

/// Un message de la cloche, dans le nouveau design.
class _NuitMessage extends StatelessWidget {
  const _NuitMessage({
    required this.entry,
    required this.menage,
    required this.onDelete,
    this.onTap,
    super.key,
  });

  final NotificationHistoryEntry entry;
  final bool menage;
  final VoidCallback onDelete;
  final VoidCallback? onTap;

  /// Le serveur écrit « du 10/01 » : ici, « du 10 janvier ». Dans ses messages
  /// (pas dans ceux du responsable), le score est en gras et ne se coupe pas en
  /// deux.
  TextSpan get _corps {
    var texte = entry.body.replaceAllMapped(
      RegExp(r'\bdu (\d{2})/(0[1-9]|1[0-2])(?![/\d])'),
      (m) => 'du ${AppFormats.dayOfMonth(int.parse(m[1]!))}\u00A0'
          '${nuitMois[int.parse(m[2]!) - 1]}',
    );
    final gris = NuitTexte.texte.enGris;
    if (entry.kind == 'custom') return TextSpan(text: texte, style: gris);
    texte = texte.replaceFirst(
      RegExp(r'(?<=[^\s.!?…])\n(?=Pense )'),
      '.\n',
    );
    final score = RegExp(r'(?<= )(\d{1,2}) - (\d{1,2})(?= )').firstMatch(texte);
    if (score == null) return TextSpan(text: texte, style: gris);
    return TextSpan(
      style: gris,
      children: [
        TextSpan(text: texte.substring(0, score.start)),
        TextSpan(
          text: '${score[1]}\u00A0–\u00A0${score[2]}',
          style: NuitTexte.texte.enFort,
        ),
        TextSpan(text: texte.substring(score.end)),
      ],
    );
  }

  static IconData _icone(String genre) => switch (genre) {
        _ when genre.startsWith('availability') => NuitIcones.calendarMonth,
        _ when genre.contains('jersey') => NuitIcones.maillot,
        _ when genre.startsWith('match_') => NuitIcones.stade,
        _ when genre.startsWith('composition') => NuitIcones.compo,
        'convocation' || 'convocation_promoted' => NuitIcones.valide,
        'convocation_demoted' => NuitIcones.hourglass,
        _ when genre.contains('motm') || genre.startsWith('live') =>
          NuitIcones.sifflet,
        'badge' ||
        'badge_unlocked' ||
        'year_ceremony' ||
        'year_wrapped' =>
          NuitIcones.trophy,
        'admin_pending_signup' => NuitIcones.groupe,
        _ => NuitIcones.annonce,
      };

  @override
  Widget build(BuildContext context) {
    final demande = !menage &&
        entry.matchId != null &&
        entry.kind.startsWith('availability');
    final d = entry.createdAt;
    final quand = '${AppFormats.weekdayLong(d)} '
        '${AppFormats.dayOfMonth(d.day)} ${AppFormats.monthLong(d).toLowerCase()}, '
        '${AppFormats.time(d)}';
    final ligne = Padding(
      padding:
          EdgeInsets.fromLTRB(14, 11, menage || onTap != null ? 9 : 14, 11),
      child: Stack(
        children: [
          // L'icône reste en face du titre, la flèche au milieu.
          Icon(_icone(entry.kind)),
          Row(
            children: [
              const SizedBox(width: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.title, style: NuitTexte.texte.enDemi),
                    if (entry.body.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text.rich(_corps),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      quand[0].toUpperCase() + quand.substring(1),
                      style: NuitTexte.petit.enGris,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (menage)
                NuitIcone(
                  NuitIcones.poubelle,
                  nom: 'Supprimer : ${entry.title}',
                  onTap: onDelete,
                )
              else if (onTap != null)
                const Icon(NuitIcones.suiv, size: 22, color: NuitCouleurs.gris),
            ],
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (menage || onTap == null)
          ligne
        else
          MergeSemantics(
            child: Semantics(
              button: true,
              child: InkWell(onTap: onTap, child: ligne),
            ),
          ),
        // La même réponse que sur l'accueil : rien si elle n'est plus ouverte.
        if (demande)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: MatchAvailabilitySelector(
              matchId: entry.matchId!,
              topSpacing: 0,
              bottomSpacing: 14,
            ),
          ),
      ],
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    super.key,
    required this.entry,
    required this.highlighted,
    required this.onDismissed,
    this.onTap,
  });

  final NotificationHistoryEntry entry;
  final bool highlighted;
  final VoidCallback onDismissed;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(AppTheme.radiusMd);

    return KeyedSubtree(
      key: key ?? ValueKey<int>(entry.id),
      child: Material(
        color: highlighted
            ? AppTheme.primaryBright.withValues(alpha: .12)
            : AppTheme.surfaceHigh.withValues(alpha: .46),
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: highlighted
                ? AppTheme.primaryBright.withValues(alpha: .45)
                : Colors.transparent,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6, right: 10),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: highlighted
                          ? AppTheme.primaryBright
                          : Colors.transparent,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.title, style: theme.textTheme.titleSmall),
                      if (entry.body.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          entry.body,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        AppFormats.dateTime(entry.createdAt),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textFaint,
                        ),
                      ),
                    ],
                  ),
                ),
                // Suppression par un bouton visible. Le glissement vers la
                // gauche se déclenchait en faisant défiler la liste avec le
                // pouce : une ligne restait coincée à moitié sortie.
                IconButton(
                  tooltip: 'Supprimer cette notification',
                  visualDensity: VisualDensity.compact,
                  onPressed: onDismissed,
                  icon: Icon(
                    Icons.delete_outlined,
                    size: 20,
                    color: AppTheme.textFaint,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryMessage extends StatelessWidget {
  const _HistoryMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppTheme.textFaint),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppTheme.textSecondary,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ],
      ),
    );
  }
}
