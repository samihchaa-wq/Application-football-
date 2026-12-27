import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/app/shell/module_navigation.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/features/matches/data/match_details_repository.dart';
import 'package:petit_filet/features/matches/domain/match_deletion_window.dart';
import 'package:petit_filet/features/matches/domain/match_model.dart';
import 'package:petit_filet/features/matches/presentation/match_form_page.dart';
import 'package:petit_filet/features/matches/presentation/matches_controller.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';

class AdminMatchOptionsButton extends ConsumerWidget {
  const AdminMatchOptionsButton({
    required this.match,
    this.icon = Icons.more_vert,
    super.key,
  });

  final MatchModel match;

  /// Icône du bouton (trois points par défaut, crayon dans la bulle de la date).
  final IconData icon;

  /// Vrai s'il reste au moins une action possible sur ce match. Sinon le
  /// crayon n'est pas affiché : les cartes ne doivent alors pas lui réserver
  /// de place, sans quoi le score se décale vers la gauche.
  static bool hasOptions(MatchModel match, {DateTime? now}) =>
      _MatchAdminOptions.of(match, now ?? ServerClock.now()).any;

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => MatchFormPage(match: match)));
    if (!context.mounted) return;
    ref.invalidate(matchDetailsProvider(match.id));
    await ref.read(matchesControllerProvider.notifier).load(allSeasons: true);
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    const titre = 'Annuler ce match\u00A0?';
    const texte = 'Il reste visible dans le calendrier, marqué annulé.';
    final confirmed = NouveauDesign.actif
        ? await nuitQuestion(
            context,
            titre: titre,
            texte: texte,
            oui: 'Annuler le match',
            non: 'Retour',
          )
        : await showDialog<bool>(
              context: context,
              builder: (dialogContext) => PfDialogue(
                scrollable: true,
                title: const Text(titre),
                content: const Text(texte),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Retour'),
                  ),
                  FilledButton(
                    style: PfButtonStyles.danger,
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: const Text('Annuler le match'),
                  ),
                ],
              ),
            ) ??
            false;
    if (!confirmed || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final failure = await ref
        .read(matchesControllerProvider.notifier)
        .cancelMatch(match.id);
    container.invalidate(matchDetailsProvider(match.id));
    messenger.showSnackBar(SnackBar(content: Text(failure ?? 'Match annulé.')));
  }

  /// Le contenu du message change selon l'état du match : pendant le Live et
  /// après la validation, la suppression emporte plus de choses qu'un simple
  /// match à venir.
  String _deleteWarning(DateTime now) {
    if (match.isFinished || match.isArchived) {
      return 'Le match, ses pronostics, ses buteurs et ses statistiques seront '
          'définitivement supprimés. Les classements seront recalculés.';
    }
    final phase = match.phase(now: now);
    if (phase == MatchDisplayPhase.live ||
        phase == MatchDisplayPhase.awaitingValidation) {
      return 'Ce match est en cours. Sa suppression efface aussi le Live '
          '(chronomètre, buts, remplacements), la composition et les '
          'pronostics. C’est définitif.';
    }
    const removed = 'Le match, les réponses des joueurs et leurs pronostics '
        'seront définitivement supprimés.';
    // Un match supprimé disparaît du calendrier sans un message, alors qu'une
    // annulation prévient les joueurs dans les sept jours qui précèdent.
    final expected = !match.isCancelled &&
        match.kickoffAt.isBefore(now.add(const Duration(days: 7)));
    return expected
        ? '$removed\n\nLes joueurs ne seront pas prévenus. Pour les prévenir, '
            'choisis plutôt «\u00A0Annuler le match\u00A0».'
        : removed;
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final now = ServerClock.now();
    final warning = _deleteWarning(now);
    // Un match déjà joué emporte son score, ses stats et les classements :
    // un simple appui ne suffit pas, il faut taper le mot de confirmation.
    final joue = isPlayedMatch(match, now: now);
    final confirmed = NouveauDesign.actif
        ? joue
            ? await nuitFeuille<bool>(
                context,
                titre: 'Supprimer ce match joué\u00A0?',
                texte: warning,
                contenu: (_) => const _SuppressionForteNuit(),
              )
            : await nuitQuestion(
                context,
                titre: 'Supprimer ce match\u00A0?',
                texte: warning,
                oui: 'Supprimer',
              )
        : await showDialog<bool>(
            context: context,
            builder: (dialogContext) => joue
                ? StrongDeleteMatchDialog(warning: warning)
                : PfDialogue(
                    scrollable: true,
                    title: const Text('Supprimer ce match\u00A0?'),
                    content: Text(warning),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Annuler'),
                      ),
                      FilledButton(
                        style: PfButtonStyles.danger,
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Supprimer'),
                      ),
                    ],
                  ),
          );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    // La carte du match, donc ce bouton, disparaît avec lui.
    final container = ProviderScope.containerOf(context, listen: false);
    final failure = await ref
        .read(matchesControllerProvider.notifier)
        .deleteMatch(match.id);
    container.invalidate(matchDetailsProvider(match.id));
    if (failure == null) {
      // La suppression recharge brièvement la liste complète. Pendant ce
      // rafraîchissement le ScrollController peut être clampé à 0 ; on force
      // donc un nouvel ancrage sur le match pertinent une fois la liste prête.
      container.read(matchesFocusRequestProvider.notifier).state++;
      messenger.showSnackBar(const SnackBar(content: Text('Match supprimé.')));
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(failure)));
  }

  Future<void> _choisit(
    BuildContext context,
    WidgetRef ref,
    String value,
  ) async {
    switch (value) {
      case 'edit':
        await _edit(context, ref);
      case 'stats':
        if (context.mounted) context.push('/matches/${match.id}/finalize');
      case 'cancel':
        await _cancel(context, ref);
      case 'delete':
        await _delete(context, ref);
    }
  }

  /// Les mêmes choix, dans une feuille qui monte du bas.
  Future<void> _feuille(
    BuildContext context,
    WidgetRef ref,
    _MatchAdminOptions options,
  ) async {
    final adversaire = match.opponentName?.trim() ?? '';
    final jour = match.kickoffAt.toClub();
    final semaine = AppFormats.weekdayLong(match.kickoffAt);
    final choix = [
      if (options.canEditIdentity) ('edit', NuitIcones.crayon, 'Modifier'),
      if (options.canEnterStats)
        ('stats', NuitIcones.barChart, 'Saisir les stats'),
      if (options.canCancel)
        ('cancel', NuitIcones.evenementNon, 'Annuler le match'),
      if (options.canDelete)
        (
          'delete',
          NuitIcones.corbeille,
          isPlayedMatch(match, now: ServerClock.now())
              ? 'Supprimer définitivement'
              : 'Supprimer',
        ),
    ];
    final value = await nuitFeuille<String>(
      context,
      titre: match.isInternal || adversaire.isEmpty
          ? 'Match entre nous'
          : adversaire,
      texte: '${semaine[0].toUpperCase()}${semaine.substring(1)} '
          '${nuitJourDeMatch(jour)}',
      contenu: (context) => NuitLignesFeuille([
        for (final (valeur, icone, mot) in choix)
          _OptionNuit(
            icone: icone,
            mot: mot,
            rouge: valeur == 'delete',
            onTap: () => Navigator.pop(context, valeur),
          ),
      ]),
      bas: (context) => NuitBouton.noir(
        'Fermer',
        onTap: () => Navigator.pop(context),
      ),
    );
    if (value != null && context.mounted) await _choisit(context, ref, value);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = _MatchAdminOptions.of(match, ServerClock.now());

    // Match validé depuis plus de 24 h : plus rien à modifier, annuler ou
    // supprimer. Le bouton ouvrirait un menu vide, on ne l'affiche pas.
    if (!options.any) return const SizedBox.shrink();

    if (NouveauDesign.actif) {
      return IconButton(
        tooltip: 'Options du match',
        constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
        icon: const Icon(NuitIcones.crayon, size: 24),
        onPressed: () => _feuille(context, ref, options),
      );
    }
    return PopupMenuButton<String>(
      tooltip: 'Options du match',
      iconSize: 26,
      padding: const EdgeInsets.all(10),
      icon: Icon(icon),
      onSelected: (value) => _choisit(context, ref, value),
      itemBuilder: (context) => [
        if (options.canEditIdentity)
          const PopupMenuItem(
            value: 'edit',
            child: _MenuRow(Icons.edit_outlined, 'Modifier'),
          ),
        if (options.canEnterStats)
          const PopupMenuItem(
            value: 'stats',
            child: _MenuRow(Icons.bar_chart_outlined, 'Saisir les stats'),
          ),
        if (options.canCancel)
          const PopupMenuItem(
            value: 'cancel',
            child: _MenuRow(Icons.event_busy_outlined, 'Annuler le match'),
          ),
        if (options.canDelete) ...[
          // Séparée des autres actions, et nommée sans ambiguïté pour un
          // match déjà joué : c'était le seul choix du menu, à un appui.
          if (options.canEditIdentity ||
              options.canEnterStats ||
              options.canCancel)
            const PopupMenuDivider(),
          PopupMenuItem(
            value: 'delete',
            child: _MenuRow(
              Icons.delete_outline,
              isPlayedMatch(match, now: ServerClock.now())
                  ? 'Supprimer définitivement…'
                  : 'Supprimer',
              color: AppTheme.error,
            ),
          ),
        ],
      ],
    );
  }
}

/// Les actions encore possibles sur un match, selon son état et l'heure.
class _MatchAdminOptions {
  const _MatchAdminOptions({
    required this.canEditIdentity,
    required this.canEnterStats,
    required this.canCancel,
    required this.canDelete,
  });

  factory _MatchAdminOptions.of(MatchModel match, DateTime now) {
    final phase = match.phase(now: now);
    final editLocked =
        isMatchAdminEditLocked(match.kickoffAt) || match.isFinished;
    return _MatchAdminOptions(
      canEditIdentity: !editLocked && !match.isCancelled,
      // Un match peut être annulé tant que son Live n'a pas démarré (même
      // après le verrou de modification) : le serveur refuse ensuite.
      canCancel: !match.isCancelled && !match.isFinished && !match.isArchived,
      canDelete: canDeleteMatch(match, now: now),
      canEnterStats: !match.isInternal &&
          !match.isArchived &&
          phase == MatchDisplayPhase.awaitingValidation,
    );
  }

  final bool canEditIdentity;
  final bool canEnterStats;
  final bool canCancel;
  final bool canDelete;

  bool get any => canEditIdentity || canEnterStats || canCancel || canDelete;
}

/// Vrai pour un match déjà joué (coup d'envoi passé, ou résultat validé) et
/// non annulé : sa suppression demande la confirmation forte.
bool isPlayedMatch(MatchModel match, {DateTime? now}) {
  if (match.isCancelled) return false;
  if (match.isFinished || match.isArchived) return true;
  return !(now ?? ServerClock.now()).isBefore(match.kickoffAt);
}

/// Mot à taper pour supprimer un match déjà joué.
const kStrongDeleteConfirmationWord = 'SUPPRIMER';

/// Majuscules ou minuscules, peu importe.
bool motDeSuppressionBon(String mot) =>
    mot.trim().toUpperCase() == kStrongDeleteConfirmationWord;

/// Confirmation forte : « Supprimer » ne s'active qu'une fois le mot
/// [kStrongDeleteConfirmationWord] tapé (majuscules ou minuscules).
@visibleForTesting
class StrongDeleteMatchDialog extends StatefulWidget {
  const StrongDeleteMatchDialog({required this.warning, super.key});

  final String warning;

  @override
  State<StrongDeleteMatchDialog> createState() =>
      _StrongDeleteMatchDialogState();
}

class _StrongDeleteMatchDialogState extends State<StrongDeleteMatchDialog> {
  final _controller = TextEditingController();

  bool get _matches => motDeSuppressionBon(_controller.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PfDialogue(
      scrollable: true,
      title: const Text('Supprimer ce match joué\u00A0?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(widget.warning),
          const SizedBox(height: 16),
          const Text('Pour confirmer, tape $kStrongDeleteConfirmationWord.'),
          const SizedBox(height: 8),
          TextField(
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              labelText: 'Mot de confirmation',
              hintText: kStrongDeleteConfirmationWord,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          style: PfButtonStyles.danger,
          onPressed: _matches ? () => Navigator.pop(context, true) : null,
          child: const Text('Supprimer'),
        ),
      ],
    );
  }
}

class _OptionNuit extends StatelessWidget {
  const _OptionNuit({
    required this.icone,
    required this.mot,
    required this.onTap,
    this.rouge = false,
  });

  final IconData icone;
  final String mot;
  final bool rouge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final couleur = rouge ? NuitCouleurs.non : NuitCouleurs.encre;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 54),
            padding: const EdgeInsets.symmetric(
              horizontal: NuitMesures.marge,
              vertical: 8,
            ),
            child: Row(
              spacing: 12,
              children: [
                Icon(icone, size: 24, color: couleur),
                Expanded(
                  child: Text(
                    mot,
                    style: NuitTexte.texte.copyWith(color: couleur),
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

/// La même confirmation forte que [StrongDeleteMatchDialog].
class _SuppressionForteNuit extends StatefulWidget {
  const _SuppressionForteNuit();

  @override
  State<_SuppressionForteNuit> createState() => _SuppressionForteNuitState();
}

class _SuppressionForteNuitState extends State<_SuppressionForteNuit> {
  final _mot = TextEditingController();

  @override
  void dispose() {
    _mot.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 20,
        children: [
          NuitChamp(
            nom: 'Pour confirmer, tape $kStrongDeleteConfirmationWord.',
            controleur: _mot,
            majuscules: TextCapitalization.characters,
            surChange: (_) => setState(() {}),
          ),
          NuitDuo(
            NuitBouton.noir(
              'Annuler',
              onTap: () => Navigator.pop(context, false),
            ),
            NuitBouton.rouge(
              'Supprimer',
              onTap: motDeSuppressionBon(_mot.text)
                  ? () => Navigator.pop(context, true)
                  : null,
            ),
          ),
        ],
      );
}

/// Une ligne de menu : icône + libellé (rouge pour une action destructive).
class _MenuRow extends StatelessWidget {
  const _MenuRow(this.icon, this.label, {this.color});

  final IconData icon;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: color),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            softWrap: false,
            overflow: TextOverflow.fade,
            style: color == null ? null : TextStyle(color: color),
          ),
        ),
      ],
    );
  }
}
