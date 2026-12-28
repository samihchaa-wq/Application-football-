import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/widgets/pf_menu_item_label.dart';
import 'package:petit_filet/features/admin/data/opponent_stadium_repository.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

class OpponentStadiumLibraryPage extends ConsumerStatefulWidget {
  const OpponentStadiumLibraryPage({
    super.key,
    this.embedded = false,
    this.onglets,
  });

  /// Dans l'écran « Équipes et stades » : pas de barre de titre propre.
  final bool embedded;

  /// Nouveau design : les onglets de cet écran, en haut de la page.
  final Widget? onglets;

  @override
  ConsumerState<OpponentStadiumLibraryPage> createState() =>
      _OpponentStadiumLibraryPageState();
}

class _OpponentStadiumLibraryPageState
    extends ConsumerState<OpponentStadiumLibraryPage> {
  final _searchController = TextEditingController();
  var _loading = true;
  var _saving = false;
  String? _error;
  List<OpponentStadium> _items = const [];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_refreshSearch);
    Future.microtask(_load);
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_refreshSearch)
      ..dispose();
    super.dispose();
  }

  void _refreshSearch() => setState(() {});

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items =
          await ref.read(opponentStadiumRepositoryProvider).fetchAll();
      if (!mounted) return;
      setState(() => _items = items);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = humanizeError(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<OpponentStadium> get _filteredItems {
    final query = _searchController.text;
    return [
      for (final item in _items)
        if (nameContains(item.name, query) ||
            nameContains(item.stadiumName ?? '', query) ||
            nameContains(item.address ?? '', query))
          item,
    ]..sort((a, b) => compareNames(a.name, b.name));
  }

  Future<void> _openEditor([OpponentStadium? item]) async {
    final result = await nuitFeuilleLibre<_OpponentStadiumDraft>(
      context,
      contenu: (_) => _OpponentStadiumEditor(
        item: item,
        prises: [
          for (final i in _items)
            if (i.id != item?.id) i.name,
        ],
      ),
    );
    if (result == null || !mounted) return;
    if (result.supprime) return _delete(item!);

    setState(() => _saving = true);
    try {
      await ref.read(opponentStadiumRepositoryProvider).save(
            id: item?.id,
            name: result.name,
            stadiumName: result.stadiumName,
            address: result.address,
          );
      await _load();
      if (!mounted) return;
      nuitMot(
        context,
        item == null ? 'Équipe ajoutée.' : 'Équipe et stade mis à jour.',
      );
      return;
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(OpponentStadium item) async {
    final confirmed = await nuitQuestion(
      context,
      titre: 'Supprimer cette équipe\u00A0?',
      texte: '${item.name} disparaît de la liste.',
      oui: 'Supprimer l’équipe',
    );
    if (!confirmed || !mounted) return;

    setState(() => _saving = true);
    try {
      await ref.read(opponentStadiumRepositoryProvider).deleteUnused(item.id);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Équipe supprimée.')));
    } catch (error) {
      if (!mounted) return;
      // Le serveur refuse (23503) une équipe liée à des matchs. Une coupure
      // réseau donnait la même explication, fausse.
      final used = error is PostgrestException && error.code == '23503';
      if (used) {
        setState(() => _saving = false);
        await showDialog<void>(
          context: context,
          builder: (context) => NuitBoite(
            titre: '${item.name} est conservée',
            texte: 'Cette équipe possède un historique de matchs. Tu peux '
                'modifier son nom, son stade ou son adresse.',
            bas: NuitBouton.noir(
              'Fermer',
              onTap: () => Navigator.pop(context),
            ),
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            used
                ? 'Cette équipe possède un historique de matchs : elle est '
                    'conservée. Tu peux modifier son nom, son stade ou son '
                    'adresse.'
                : humanizeError(error),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _nuit(List<OpponentStadium> items) => NuitPage(
        titre: 'Équipes et stades',
        surTire: _load,
        bas: NuitBouton.rouge(
          'Ajouter une équipe',
          occupe: _saving,
          onTap: _loading || _error != null ? null : () => _openEditor(),
        ),
        enfants: [
          if (widget.onglets != null) widget.onglets!,
          if (_loading && _items.isEmpty)
            const NuitSeule.attend()
          else if (_error != null)
            NuitSeule(
              ton: NuitTon.clair,
              icone: NuitIcones.sansReseau,
              titre: 'Chargement impossible',
              texte: _error,
              bouton: NuitBouton.noir('Réessayer', onTap: _load),
            )
          else if (_items.isEmpty)
            const NuitSeule(
              ton: NuitTon.clair,
              icone: NuitIcones.stade,
              titre: 'Aucune équipe enregistrée',
              texte: 'Chaque adversaire d’un match créé arrive aussi ici.',
            )
          else ...[
            NuitRecherche(controleur: _searchController, actif: !_saving),
            if (items.isEmpty)
              const NuitBulle(
                interieur: NuitBulle.dans,
                child: Text('Aucune équipe trouvée.'),
              )
            else
              NuitBulle(
                titre: AppFormats.counted(items.length, 'équipe'),
                child: NuitLignes([
                  for (final item in items)
                    NuitLigne(
                      nom: item.name,
                      dit: '${item.stadiumName ?? 'Stade non renseigné'}\n'
                          '${item.address ?? 'Adresse non renseignée'}',
                      onTap: _saving ? null : () => _openEditor(item),
                      chevron: true,
                    ),
                ]),
              ),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final items = _filteredItems;
    return _nuit(items);
  }
}

class _OpponentStadiumEditor extends StatefulWidget {
  const _OpponentStadiumEditor({this.item, this.prises = const []});

  final OpponentStadium? item;

  /// Les noms des autres équipes : pas deux fois la même.
  final List<String> prises;

  @override
  State<_OpponentStadiumEditor> createState() => _OpponentStadiumEditorState();
}

class _OpponentStadiumEditorState extends State<_OpponentStadiumEditor> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _stadiumController;
  late final TextEditingController _addressController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.item?.name ?? '');
    _stadiumController = TextEditingController(
      text: widget.item?.stadiumName ?? '',
    );
    _addressController = TextEditingController(
      text: widget.item?.address ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _stadiumController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _enregistre() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      _OpponentStadiumDraft(
        name: _nameController.text.trim(),
        stadiumName: nullableTrim(_stadiumController.text),
        address: nullableTrim(_addressController.text),
      ),
    );
  }

  Widget _nuit() => Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              namesRoute: true,
              child: Text(
                widget.item == null ? 'Nouvelle équipe' : 'Modifier l’équipe',
                style: NuitTexte.grand,
              ),
            ),
            const SizedBox(height: 14),
            NuitChamp(
              nom: 'Équipe',
              controleur: _nameController,
              max: 120,
              autofocus: widget.item == null,
              action: TextInputAction.next,
              majuscules: TextCapitalization.words,
              validateur: (raw) {
                final value = raw?.trim() ?? '';
                if (value.length < 2) return 'Nom trop court';
                return widget.prises.any((n) => nameKey(n) == nameKey(value))
                    ? 'Cette équipe existe déjà.'
                    : null;
              },
            ),
            const SizedBox(height: 14),
            NuitChamp(
              nom: 'Stade',
              controleur: _stadiumController,
              max: 120,
              action: TextInputAction.next,
              majuscules: TextCapitalization.words,
            ),
            const SizedBox(height: 14),
            NuitAdresse(nom: 'Adresse', controleur: _addressController),
            const SizedBox(height: 20),
            NuitDuo(
              NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
              NuitBouton.rouge('Enregistrer', onTap: _enregistre),
            ),
            if (widget.item != null) ...[
              const SizedBox(height: 10),
              NuitBouton.noir(
                'Supprimer l’équipe',
                onTap: () => Navigator.pop(
                  context,
                  const _OpponentStadiumDraft.supprime(),
                ),
              ),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return _nuit();
  }
}

class _OpponentStadiumDraft {
  const _OpponentStadiumDraft({
    required this.name,
    required this.stadiumName,
    required this.address,
  }) : supprime = false;

  /// Nouveau design : supprimer est dans la feuille.
  const _OpponentStadiumDraft.supprime()
      : name = '',
        stadiumName = null,
        address = null,
        supprime = true;

  final bool supprime;
  final String name;
  final String? stadiumName;
  final String? address;
}
