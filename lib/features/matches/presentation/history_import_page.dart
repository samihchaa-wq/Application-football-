import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/widgets/pf_info_button.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/features/matches/data/calendar_history_repository.dart';
import 'package:petit_filet/features/matches/data/history_entry_repository.dart';
import 'package:petit_filet/features/matches/domain/history_import_batch.dart';
import 'package:petit_filet/features/matches/domain/history_match_draft.dart';
import 'package:petit_filet/features/matches/data/history_file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Choix local et prévisualisation du fichier, sans transfert avant accord.
class HistoryImportPage extends ConsumerStatefulWidget {
  const HistoryImportPage({
    this.choisit = pickHistoryJsonFile,
    super.key,
  });

  /// Ouvre le choix du fichier ; les essais en donnent un tout prêt.
  final Future<HistorySelectedFile?> Function() choisit;

  @override
  ConsumerState<HistoryImportPage> createState() => _HistoryImportPageState();
}

class _HistoryImportPageState extends ConsumerState<HistoryImportPage> {
  HistoryEntryContext? _entry;
  HistoryImportBatch? _batch;
  String? _fileName;
  String? _error;
  bool _loading = true;
  bool _importing = false;
  String? _result;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final entry =
          await ref.read(historyEntryRepositoryProvider).fetchContext();
      if (!mounted) return;
      setState(() {
        _entry = entry;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = humanizeError(error);
        _loading = false;
      });
    }
  }

  Future<void> _chooseFile() async {
    final entry = _entry;
    if (entry == null || _importing) return;
    try {
      final selected = await widget.choisit();
      if (selected == null || !mounted) return;
      final parsed = HistoryImportBatch.parse(
        selected.content,
        ServerClock.now().toClub(),
      );
      setState(() {
        _batch = parsed;
        _fileName = selected.name;
        _error = null;
        _result = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _batch = null;
        _fileName = null;
        _error = NouveauDesign.actif && error is FormatException
            ? 'Ce fichier n’a pas la bonne forme. Redemande-le à ton IA avec '
                'le message copié.'
            : error is FormatException
                ? error.message
                : humanizeError(error);
      });
    }
  }

  Future<void> _import() async {
    final batch = _batch;
    final entry = _entry;
    if (_importing || batch == null || entry == null) return;
    // Nouveau design : la liste vérifiée et le bouton qui dit combien de
    // matchs partent font déjà office de confirmation.
    final yes = NouveauDesign.actif ||
        await showDialog<bool>(
              context: context,
              builder: (dialog) => PfDialogue(
                scrollable: true,
                title: const Text('Importer les matchs\u00A0?'),
                content: Text(
                  'Ajouter ${_matches(batch.count)} à ton équipe\u00A0? '
                  'Ceux déjà présents seront ignorés. Si un match existe déjà avec '
                  'd’autres informations, rien n’est importé.',
                ),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: const Text('Annuler')),
                  FilledButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: const Text('Importer')),
                ],
              ),
            ) ==
            true;
    if (!yes || !mounted) return;
    setState(() => _importing = true);
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      final result = await container
          .read(historyEntryRepositoryProvider)
          .importMatches(batch, entry);
      refreshHistoricalArchives(container);
      if (!mounted) return;
      setState(() {
        _result = '${_matches(result.imported)} '
            '${AppFormats.plural(result.imported, 'importé')}, '
            '${result.skipped} déjà '
            '${AppFormats.plural(result.skipped, 'présent')}.';
        _batch = null;
        _fileName = null;
        _error = null;
      });
      if (NouveauDesign.actif) nuitMot(context, _result!);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = frenchDates(humanizeError(error)));
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  static String _matches(int count) =>
      AppFormats.counted(count, 'match', 'matchs');

  Future<void> _copyPrompt() => copyLinkOrShow(
        context,
        link: _prompt,
        title: NouveauDesign.actif ? 'Message à copier' : 'Prompt',
        copiedMessage: NouveauDesign.actif
            ? 'Message copié. Colle-le dans ton IA.'
            : 'Prompt copié. Colle-le dans ton IA.',
      );

  Widget _nuit() {
    final batch = _batch;
    const dedans = EdgeInsets.fromLTRB(14, 4, 14, 14);
    return NuitPage(
      titre: 'Importer l’historique',
      centre: _loading || _entry == null,
      bas: batch == null
          ? null
          : NuitBouton.rouge(
              _importing
                  ? 'Import en cours…'
                  : 'Importer ${_matches(batch.count)}',
              key: const Key('history-import-confirm'),
              occupe: _importing,
              onTap: _import,
            ),
      enfants: _loading
          ? const [NuitSeule.attend()]
          : _entry == null
              ? [
                  NuitSeule(
                    ton: NuitTon.clair,
                    icone: NuitIcones.sansReseau,
                    titre: 'Chargement impossible',
                    texte: _error,
                    bouton: NuitBouton.noir(
                      'Réessayer',
                      onTap: () {
                        setState(() => _loading = true);
                        _load();
                      },
                    ),
                  ),
                ]
              : [
                  NuitBulle(
                    titre: '1. Préparer le fichier',
                    interieur: dedans,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Copie ce message, colle-le dans une IA avec tes '
                          'anciens matchs. Elle te rend un fichier.',
                          style: NuitTexte.texte,
                        ),
                        const SizedBox(height: 10),
                        NuitBouton.noir(
                          'Copier le message',
                          key: const Key('history-import-copy-prompt'),
                          icone: NuitIcones.copier,
                          onTap: _copyPrompt,
                        ),
                      ],
                    ),
                  ),
                  NuitBulle(
                    titre: '2. Choisir le fichier',
                    interieur: dedans,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '400 matchs au plus. Rien n’est envoyé avant ta '
                          'confirmation.',
                          style: NuitTexte.texte,
                        ),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Semantics(
                              liveRegion: true,
                              child: Text(
                                _error!,
                                style: NuitTexte.petit
                                    .copyWith(color: NuitCouleurs.non),
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        NuitBouton.noir(
                          batch == null
                              ? 'Choisir le fichier'
                              : 'Choisir un autre fichier',
                          key: const Key('history-import-select'),
                          icone: NuitIcones.document,
                          onTap: _importing ? null : _chooseFile,
                        ),
                      ],
                    ),
                  ),
                  if (batch != null)
                    NuitBulle(
                      titre: '3. Vérifier avant d’importer',
                      teinte: NuitTeinte.marine,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          NuitLignes([
                            for (final m in batch.matches.take(20))
                              NuitLigne(
                                nom: '${m['opponent']}',
                                dit: _jour('${m['date']}'),
                                etat:
                                    '${m['score_for']} à ${m['score_against']}',
                              ),
                          ]),
                          NuitPrecision(
                            '${batch.count > 20 ? 'Et ${batch.count - 20} '
                                '${AppFormats.plural(batch.count - 20, 'autre')}. ' : ''}'
                            'Les matchs déjà présents seront ignorés.',
                            haut: 10,
                          ),
                        ],
                      ),
                    ),
                ],
    );
  }

  static String _jour(String iso) {
    final d = DateTime.parse(iso);
    return '${d.day == 1 ? '1er' : d.day} ${nuitMois[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    final batch = _batch;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: PfAppBar(
        title: const Text('Importer l’historique'),
        actions: const [
          PfInfoButton(
            key: Key('history-import-info'),
            title: 'Importer l’historique',
            message: 'Transfère les anciens matchs de ton équipe. Aucune '
                'donnée ne quitte ton appareil avant confirmation.\n\n'
                '1. Fournis tes anciens matchs et le prompt à ton IA, puis '
                'demande historique_petit_filet.json. Contrôle les '
                'informations générées.\n\n'
                '2. Maximum 400 matchs jusqu’à aujourd’hui, y compris dans '
                'une saison déjà suivie. Les doublons sont contrôlés. '
                'N’inclus aucune donnée inutile.',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                    child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('1. Préparer le fichier',
                          style: theme.textTheme.titleMedium),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        key: const Key('history-import-copy-prompt'),
                        onPressed: _copyPrompt,
                        child: const Text('Copier le prompt pour mon IA'),
                      ),
                    ],
                  ),
                )),
                const SizedBox(height: 12),
                Card(
                    child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('2. Choisir le document JSON',
                          style: theme.textTheme.titleMedium),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        key: const Key('history-import-select'),
                        onPressed:
                            _entry == null || _importing ? null : _chooseFile,
                        child: const Text('Choisir le fichier'),
                      ),
                      if (_fileName != null) ...[
                        const SizedBox(height: 8),
                        Text(_fileName!),
                      ],
                    ],
                  ),
                )),
                const SizedBox(height: 12),
                if (_error != null)
                  Text(_error!,
                      style: TextStyle(color: theme.colorScheme.error)),
                if (_entry == null)
                  FilledButton(
                      onPressed: () {
                        setState(() => _loading = true);
                        _load();
                      },
                      child: const Text('Réessayer')),
                if (batch != null)
                  Card(
                      child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('3. Vérifier avant import',
                            style: theme.textTheme.titleMedium),
                        Text('${_matches(batch.count)} à importer.'),
                        for (final match in batch.matches.take(20))
                          ListTile(
                            dense: true,
                            title: Text(frenchDates(
                                "${match['date']} — ${match['opponent']}")),
                            subtitle: Text(
                                "${match['score_for']} – ${match['score_against']}"),
                          ),
                        if (batch.count > 20)
                          Text('Et ${batch.count - 20} autres.'),
                        const SizedBox(height: 8),
                        FilledButton(
                          key: const Key('history-import-confirm'),
                          onPressed: _importing ? null : _import,
                          child: Text(_importing
                              ? 'Import en cours…'
                              : 'Confirmer l’import'),
                        ),
                      ],
                    ),
                  )),
                if (_result != null)
                  Text(_result!, key: const Key('history-import-result')),
              ],
            ),
    );
  }
}

const _prompt = '''
Convertis les anciens matchs de mon équipe [NOM] en fichier JSON UTF-8
compatible avec Petit Filet. N'invente aucune information.
Exclus uniquement les matchs sans date, adversaire ou score exact.
Pour toute autre information inconnue, OMETS la propriété.
Réponds uniquement avec un JSON valide :
{"format":"petit-filet-historique","version":1,"matches":[...]}.
Chaque match possède obligatoirement :
{"date":"AAAA-MM-JJ","opponent":"Adversaire","score_for":0,
"score_against":0}.
Ajoute "is_home":true/false et "match_type":"championnat"/"amical"
uniquement s’ils sont connus avec certitude.
Le score est toujours présenté du point de vue de MON ÉQUIPE.
Si connus, ajoute "time":"HH:MM", "address", "present":[{"name":"Prénom Nom"}],
"scorers":[{"name":"Prénom Nom","goals":1}], "motm":[{"name":"Prénom Nom"}],
"formation", "starters" et "bench". N'invente pas de joueurs ni de composition.
Classe chronologiquement, conserve l'orthographe des noms, signale séparément
les matchs exclus et ambiguïtés. N'inclus aucun mot de passe, e-mail,
téléphone ou donnée personnelle inutile. Nom du fichier :
historique_petit_filet.json.
''';
