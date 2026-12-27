import 'package:go_router/go_router.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/license/data/license_repository.dart';
import 'package:petit_filet/features/license/domain/license_models.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';

/// Espace « Licence » de l'admin : qui a payé sa licence, et qui a payé les
/// autres dépenses de la saison (ajoutées avec « + », renommables). Chaque
/// saison a ses propres dépenses.
class LicensePage extends ConsumerStatefulWidget {
  const LicensePage({super.key});

  @override
  ConsumerState<LicensePage> createState() => _LicensePageState();
}

class _LicensePageState extends ConsumerState<LicensePage> {
  bool _onlyUnpaid = false;

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  /// Exécute une écriture puis recharge ; signale l'échec.
  Future<void> _run(
    Future<void> Function() action, {
    required String seasonId,
  }) async {
    // La page peut être quittée avant la réponse.
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await action();
    } catch (error) {
      _toast('Enregistrement impossible. ${humanizeError(error)}');
    }
    container.invalidate(licenseExpensesProvider(seasonId));
    container.invalidate(seasonLicensesProvider(seasonId));
  }

  Future<String?> _askLabel({String initial = '', required String title}) {
    return showDialog<String>(
      context: context,
      builder: (_) => _LabelDialog(title: title, initial: initial),
    );
  }

  Future<void> _addExpense(String seasonId) async {
    final label = await _askLabel(title: 'Nouvelle dépense');
    if (label == null) return;
    await _run(
      () => ref.read(licenseRepositoryProvider).addExpense(seasonId, label),
      seasonId: seasonId,
    );
  }

  Future<void> _editExpense(LicenseExpense expense, String seasonId) async {
    final choice = NouveauDesign.actif
        ? await nuitFeuille<String>(
            context,
            titre: expense.label,
            contenu: (context) => NuitLignesFeuille([
              NuitLigne(
                icone: NuitIcones.modifier,
                nom: 'Renommer',
                onTap: () => Navigator.pop(context, 'rename'),
              ),
              NuitLigne(
                icone: NuitIcones.poubelle,
                nom: 'Supprimer cette dépense',
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            ]),
            bas: (context) => NuitBouton.noir(
              'Fermer',
              onTap: () => Navigator.pop(context),
            ),
          )
        : await showModalBottomSheet<String>(
            context: context,
            builder: (_) => SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text('Renommer'),
                    onTap: () => Navigator.pop(context, 'rename'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.delete_outline),
                    title: const Text('Supprimer cette dépense'),
                    onTap: () => Navigator.pop(context, 'delete'),
                  ),
                ],
              ),
            ),
          );
    if (!mounted || choice == null) return;
    final repository = ref.read(licenseRepositoryProvider);
    if (choice == 'rename') {
      final label = await _askLabel(title: 'Renommer', initial: expense.label);
      if (label == null) return;
      await _run(() => repository.renameExpense(expense.id, label),
          seasonId: seasonId);
    } else {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => PfDialogue(
          scrollable: true,
          title: Text('Supprimer «\u00A0${expense.label}\u00A0» ?'),
          content: const Text(
              'Les paiements cochés pour cette dépense seront effacés.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                NouveauDesign.actif ? 'Supprimer la dépense' : 'Supprimer',
              ),
            ),
          ],
        ),
      );
      if (ok != true) return;
      await _run(() => repository.deleteExpense(expense.id),
          seasonId: seasonId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final seasonAsync = ref.watch(openSeasonIdProvider);
    if (NouveauDesign.actif) {
      return seasonAsync.when(
        skipLoadingOnRefresh: true,
        loading: () => _nuitSeule(
          const PfDelayedReveal(child: NuitSeule.attend()),
        ),
        error: (error, _) => _nuitPanne(
          error,
          () => ref.invalidate(openSeasonIdProvider),
        ),
        data: (seasonId) => seasonId == null
            ? _nuitSeule(
                NuitSeule(
                  ton: NuitTon.petit,
                  ecart: 34,
                  icone: NuitIcones.calendarMonth,
                  titre: 'Aucune saison ouverte',
                  texte: 'Les licences se comptent saison par saison. '
                      'Ouvre d’abord une saison.',
                  bouton: NuitBouton.noir(
                    'Voir les saisons',
                    onTap: () => context.push('/admin/season'),
                  ),
                ),
              )
            : _body(seasonId),
      );
    }
    return Scaffold(
      appBar: PfAppBar(title: const Text('Licence')),
      body: seasonAsync.when(
        loading: () => const Center(child: PfProgressIndicator()),
        error: (error, _) => _Message(
          'Impossible de charger la saison. ${humanizeError(error)}',
          onRetry: () => ref.invalidate(openSeasonIdProvider),
        ),
        data: (seasonId) => seasonId == null
            ? const _Message('Aucune saison ouverte.')
            : _body(seasonId),
      ),
    );
  }

  Widget _nuitSeule(Widget w) => NuitPage(
        titre: 'Licences et dépenses',
        centre: true,
        enfants: [w],
      );

  Widget _nuitPanne(Object error, VoidCallback surReessai) => _nuitSeule(
        NuitSeule(
          ton: NuitTon.petit,
          ecart: 34,
          icone: NuitIcones.erreur,
          titre: 'Impossible de charger les licences',
          texte: phraseDePanne(error, 'Vérifie ta connexion, puis réessaie.'),
          bouton: NuitBouton.rouge('Réessayer', onTap: surReessai),
        ),
      );

  Widget _nuit({
    required String seasonId,
    required List<RosterPlayer> players,
    required List<RosterPlayer> shown,
    required SeasonLicenses paid,
    required List<LicenseExpense> expenses,
    required bool Function(RosterPlayer) upToDate,
    required Future<void> Function() relit,
  }) {
    final repository = ref.read(licenseRepositoryProvider);
    Widget total(String nom, int n, {VoidCallback? onTap}) => Semantics(
          container: true,
          button: onTap != null,
          child: InkWell(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 58),
              padding: const EdgeInsets.fromLTRB(14, 9, 9, 9),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(nom, style: NuitTexte.texte),
                        const SizedBox(height: 7),
                        _Jauge(players.isEmpty ? 0 : n / players.length),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '$n sur ${players.length}',
                    style: NuitTexte.texte.enChiffres,
                  ),
                  const SizedBox(width: 12),
                  if (onTap == null)
                    const SizedBox(width: 22)
                  else
                    const Icon(
                      NuitIcones.suiv,
                      size: 22,
                      color: NuitCouleurs.gris,
                    ),
                ],
              ),
            ),
          ),
        );
    return NuitPage(
      titre: 'Licences et dépenses',
      surTire: relit,
      enfants: [
        NuitBulle(
          titre: 'Payé cette saison',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NuitLignes([
                total(
                  'Licence',
                  players.where((p) => paid.hasPaidLicense(p.id)).length,
                ),
                for (final e in expenses)
                  total(
                    e.label,
                    players
                        .where((p) => paid.hasPaidExpense(e.id, p.id))
                        .length,
                    onTap: () => _editExpense(e, seasonId),
                  ),
              ]),
              Padding(
                padding: NuitBulle.dans,
                child: NuitBouton.noir(
                  'Ajouter une dépense',
                  icone: NuitIcones.ajouter,
                  onTap: () => _addExpense(seasonId),
                ),
              ),
            ],
          ),
        ),
        if (players.isNotEmpty)
          NuitOnglets<bool>(
            nom: 'Joueurs affichés',
            choix: [
              (false, 'Tous (${players.length})'),
              (true, 'Impayés (${players.where((p) => !upToDate(p)).length})'),
            ],
            valeur: _onlyUnpaid,
            onChange: (v) => setState(() => _onlyUnpaid = v),
          ),
        if (players.isEmpty)
          NuitSeule(
            ton: NuitTon.petit,
            ecart: 34,
            icone: NuitIcones.groupe,
            titre: 'Aucun joueur dans l’effectif',
            texte: 'Ajoute les joueurs de la saison, ils apparaîtront ici.',
            bouton: NuitBouton.noir(
              'Voir l’effectif',
              onTap: () => context.push('/admin'),
            ),
          )
        else if (shown.isEmpty)
          const NuitSeule(
            ton: NuitTon.petit,
            icone: NuitIcones.check,
            titre: 'Tout le monde est à jour',
            texte: 'Plus aucun paiement n’est attendu.',
          )
        else
          NuitBulle(
            child: NuitLignes([
              for (final p in shown)
                Padding(
                  key: ValueKey(p.id),
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          PlayerAvatar(
                            photoUrl: p.photoUrl,
                            name: p.displayName,
                            lastName: p.lastName,
                            isGoalkeeper: p.isGoalkeeper,
                            size: 44,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _playerName(p),
                              style: NuitTexte.texte.enDemi,
                            ),
                          ),
                          if (upToDate(p))
                            Text(
                              'À jour',
                              style: NuitTexte.petit
                                  .copyWith(color: NuitCouleurs.gagne),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _Paiement(
                            'Licence',
                            pour: _playerName(p),
                            paye: paid.hasPaidLicense(p.id),
                            onChange: (v) => _run(
                              () => repository.setLicensePaid(p.id, v),
                              seasonId: seasonId,
                            ),
                          ),
                          for (final e in expenses)
                            _Paiement(
                              e.label,
                              pour: _playerName(p),
                              paye: paid.hasPaidExpense(e.id, p.id),
                              onChange: (v) => _run(
                                () => repository.setExpensePaid(e.id, p.id, v),
                                seasonId: seasonId,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ]),
          ),
      ],
    );
  }

  Widget _body(String seasonId) {
    final rosterAsync = ref.watch(rosterProvider(seasonId));
    final licensesAsync = ref.watch(seasonLicensesProvider(seasonId));
    final expensesAsync = ref.watch(licenseExpensesProvider(seasonId));

    final error =
        rosterAsync.error ?? licensesAsync.error ?? expensesAsync.error;
    void relance() {
      ref.invalidate(rosterProvider(seasonId));
      ref.invalidate(seasonLicensesProvider(seasonId));
      ref.invalidate(licenseExpensesProvider(seasonId));
    }

    if (error != null && NouveauDesign.actif) return _nuitPanne(error, relance);
    if (error != null) {
      return _Message(
        'Impossible de charger les licences. ${humanizeError(error)}',
        onRetry: relance,
      );
    }
    final roster = rosterAsync.asData?.value;
    final paid = licensesAsync.asData?.value;
    final expenses = expensesAsync.asData?.value;
    if (roster == null || paid == null || expenses == null) {
      if (NouveauDesign.actif) {
        return _nuitSeule(const PfDelayedReveal(child: NuitSeule.attend()));
      }
      return const Center(child: PfProgressIndicator());
    }

    final players = roster.where((p) => p.isActive).toList()
      ..sort((a, b) => compareNames(a.fullName, b.fullName));
    bool upToDate(RosterPlayer p) =>
        paid.hasPaidLicense(p.id) &&
        expenses.every((e) => paid.hasPaidExpense(e.id, p.id));
    final shown =
        _onlyUnpaid ? players.where((p) => !upToDate(p)).toList() : players;
    final repository = ref.read(licenseRepositoryProvider);

    Future<void> relit() async {
      relance();
      await ref.read(seasonLicensesProvider(seasonId).future);
    }

    if (NouveauDesign.actif) {
      return _nuit(
        seasonId: seasonId,
        players: players,
        shown: shown,
        paid: paid,
        expenses: expenses,
        upToDate: upToDate,
        relit: relit,
      );
    }
    return RefreshIndicator(
      onRefresh: relit,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Licences payées : '
                    '${players.where((p) => paid.hasPaidLicense(p.id)).length}'
                    ' / ${players.length}',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  // Renommer / supprimer une dépense se fait ici, une seule
                  // fois pour tout le club, pas sur chaque joueur.
                  for (final e in expenses)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${e.label} : '
                            '${players.where((p) => paid.hasPaidExpense(e.id, p.id)).length}'
                            ' / ${players.length}',
                          ),
                        ),
                        IconButton(
                          tooltip:
                              'Renommer ou supprimer «\u00A0${e.label}\u00A0»',
                          icon: const Icon(Icons.more_horiz),
                          visualDensity: VisualDensity.compact,
                          onPressed: () => _editExpense(e, seasonId),
                        ),
                      ],
                    ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _addExpense(seasonId),
                        icon: const Icon(Icons.add),
                        label: const Text('Ajouter une dépense'),
                      ),
                      FilterChip(
                        label: const Text('Impayés seulement'),
                        selected: _onlyUnpaid,
                        onSelected: (value) =>
                            setState(() => _onlyUnpaid = value),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (shown.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  players.isEmpty
                      ? 'Aucun joueur dans l’effectif.'
                      : 'Tout le monde est à jour.',
                ),
              ),
            ),
          for (final player in shown)
            Card(
              key: ValueKey(player.id),
              margin: const EdgeInsets.only(bottom: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                    child: Text(
                      _playerName(player),
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  // Nom du joueur dans ce qui est lu : sinon le lecteur
                  // d'écran répétait « Licence, case cochée » sans dire pour
                  // qui.
                  CheckboxListTile(
                    dense: true,
                    visualDensity: const VisualDensity(vertical: -3),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      'Licence',
                      semanticsLabel: 'Licence\u00A0: ${_playerName(player)}',
                    ),
                    value: paid.hasPaidLicense(player.id),
                    onChanged: (value) => _run(
                      () =>
                          repository.setLicensePaid(player.id, value ?? false),
                      seasonId: seasonId,
                    ),
                  ),
                  for (final e in expenses)
                    CheckboxListTile(
                      dense: true,
                      visualDensity: const VisualDensity(vertical: -3),
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        e.label,
                        semanticsLabel:
                            '${e.label}\u00A0: ${_playerName(player)}',
                      ),
                      value: paid.hasPaidExpense(e.id, player.id),
                      onChanged: (value) => _run(
                        () => repository.setExpensePaid(
                            e.id, player.id, value ?? false),
                        seasonId: seasonId,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.onRetry});

  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(text),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: onRetry, child: const Text('Réessayer')),
          ],
        ],
      );
}

class _LabelDialog extends StatefulWidget {
  const _LabelDialog({required this.title, required this.initial});

  final String title;
  final String initial;

  @override
  State<_LabelDialog> createState() => _LabelDialogState();
}

class _LabelDialogState extends State<_LabelDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.length < 2) {
      setState(() => _error = 'Écris au moins 2 caractères.');
      return;
    }
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => PfDialogue(
        scrollable: true,
        title: Text(widget.title),
        content: NouveauDesign.actif
            ? NuitChamp(
                nom: 'Nom de la dépense',
                controleur: _controller,
                exemple: 'Survêtement',
                autofocus: true,
                max: 60,
                majuscules: TextCapitalization.sentences,
                erreur: _error,
                surChange: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                surEnvoi: (_) => _submit(),
              )
            : TextField(
                controller: _controller,
                autofocus: true,
                maxLength: 60,
                decoration: InputDecoration(
                  labelText: 'Nom de la dépense',
                  errorText: _error,
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
              onPressed: _submit,
              child: Text(NouveauDesign.actif ? 'Enregistrer' : 'Valider')),
        ],
      );
}

String _playerName(RosterPlayer player) =>
    player.fullName.isEmpty ? player.displayName : player.fullName;

/// La part déjà payée.
class _Jauge extends StatelessWidget {
  const _Jauge(this.part);

  final double part;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 6,
            child: ColoredBox(
              color: NuitCouleurs.sol,
              child: AnimatedFractionallySizedBox(
                duration: NuitMouvement.dureeDe(context),
                curve: NuitMouvement.doux,
                alignment: Alignment.centerLeft,
                widthFactor: part,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: NuitCouleurs.gagne,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Un paiement d'un joueur : vert et coché quand il est reçu.
class _Paiement extends StatelessWidget {
  const _Paiement(
    this.nom, {
    required this.pour,
    required this.paye,
    required this.onChange,
  });

  final String nom;
  final String pour;
  final bool paye;
  final ValueChanged<bool> onChange;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        checked: paye,
        label: '$nom, $pour',
        onTap: () => onChange(!paye),
        excludeSemantics: true,
        child: NuitAppui(
          onTap: () => onChange(!paye),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
            decoration: BoxDecoration(
              color: paye ? NuitTeinte.vert.bandeau : NuitCouleurs.sol,
              borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: paye ? Colors.white : null,
                    border: paye
                        ? null
                        : Border.all(color: NuitCouleurs.bord, width: 2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: AnimatedScale(
                    scale: paye ? 1 : 0,
                    duration: NuitMouvement.dureeDe(context),
                    curve: NuitMouvement.ressort,
                    child: Icon(
                      NuitIcones.check,
                      size: 18,
                      color: NuitTeinte.vert.fond,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(child: Text(nom, style: NuitTexte.texte)),
              ],
            ),
          ),
        ),
      );
}
