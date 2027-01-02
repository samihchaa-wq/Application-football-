import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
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
  static const _taille = 20;
  int _debut = 0;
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
        _debut = 0;
        _error = null;
        _result = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _batch = null;
        _error = error is FormatException
            ? frenchDates(error.message)
            : humanizeError(error);
      });
    }
  }

  Future<void> _import() async {
    final batch = _batch;
    final entry = _entry;
    if (_importing || batch == null || entry == null) return;
    // La liste vérifiée et le bouton qui dit combien de matchs partent font
    // déjà office de confirmation.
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
        _error = null;
      });
      nuitMot(context, _result!);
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
        title: 'Message à copier',
        copiedMessage: 'Message copié. Colle-le dans ton IA.',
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
                          'Avant de solliciter une IA, retire les coordonnées '
                          'et remplace les noms par des codes. Rétablis les '
                          'noms dans le fichier sur ton appareil.',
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
                          '400 matchs au plus. Petit Filet reçoit le fichier '
                          'uniquement après ta confirmation.',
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
                          if (batch.count > _taille)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                IconButton(
                                  tooltip: 'Matchs précédents',
                                  onPressed: _debut == 0 ? null : _precedents,
                                  icon: const Icon(Icons.chevron_left),
                                ),
                                Flexible(
                                  child: Text(
                                    'Page ${_debut ~/ _taille + 1} sur '
                                    '${(batch.count / _taille).ceil()}',
                                    style: NuitTexte.texte,
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Matchs suivants',
                                  onPressed: _debut + _taille >= batch.count
                                      ? null
                                      : _suivants,
                                  icon: const Icon(Icons.chevron_right),
                                ),
                              ],
                            ),
                          NuitLignes([
                            for (final m
                                in batch.matches.skip(_debut).take(_taille))
                              NuitLigne(
                                nom: '${m['opponent']}',
                                dit: _details(m),
                                etat:
                                    '${m['score_for']} à ${m['score_against']}',
                              ),
                          ]),
                          const NuitPrecision(
                            'Les matchs déjà présents ne seront pas remplacés.',
                            haut: 10,
                          ),
                        ],
                      ),
                    ),
                ],
    );
  }

  void _precedents() => setState(() => _debut -= _taille);
  void _suivants() => setState(() => _debut += _taille);

  static String _details(Map<String, dynamic> match) {
    final lignes = [_jour('${match['date']}')];
    for (final (champ, titre) in const [
      ('present', 'Présents'),
      ('starters', 'Titulaires'),
      ('bench', 'Banc'),
      ('scorers', 'Buteurs'),
      ('motm', 'Homme du match'),
    ]) {
      final joueurs = match[champ];
      if (joueurs is! List || joueurs.isEmpty) continue;
      final noms = joueurs.map((j) => champ == 'scorers'
          ? "${j['name']} (${j['goals']})"
          : "${j['name']}");
      lignes.add('$titre · ${noms.join(', ')}');
    }
    return lignes.join('\n');
  }

  static String _jour(String iso) {
    final d = DateTime.parse(iso);
    return '${d.day == 1 ? '1er' : d.day} ${nuitMois[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

const _prompt = '''
Convertis les anciens matchs de mon équipe [NOM] en fichier JSON UTF-8
compatible avec Petit Filet. N'invente aucune information.
Conserve les codes de joueurs tels quels, sans chercher leur identité.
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
Si connus, ajoute "time":"HH:MM", "address", "present":[{"name":"J01"}],
"scorers":[{"name":"J01","goals":1}], "motm":[{"name":"J01"}],
"formation", "starters" et "bench". N'invente pas de joueurs ni de composition.
Classe chronologiquement, conserve l'orthographe des noms, signale séparément
les matchs exclus et ambiguïtés. N'inclus aucun mot de passe, e-mail,
téléphone ou donnée personnelle inutile. Nom du fichier :
historique_petit_filet.json.
''';
