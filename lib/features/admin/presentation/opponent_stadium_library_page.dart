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
    final result = NouveauDesign.actif
        ? await nuitFeuilleLibre<_OpponentStadiumDraft>(
            context,
            contenu: (_) => _OpponentStadiumEditor(
              item: item,
              prises: [
                for (final i in _items)
                  if (i.id != item?.id) i.name,
              ],
            ),
          )
        : await showModalBottomSheet<_OpponentStadiumDraft>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (context) => _OpponentStadiumEditor(item: item),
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
      if (NouveauDesign.actif) {
        nuitMot(
          context,
          item == null ? 'Équipe ajoutée.' : 'Équipe et stade mis à jour.',
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            item == null
                ? 'Équipe ajoutée à la bibliothèque.'
                : 'Équipe et stade mis à jour.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(humanizeError(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(OpponentStadium item) async {
    final confirmed = NouveauDesign.actif
        ? await nuitQuestion(
            context,
            titre: 'Supprimer cette équipe\u00A0?',
            texte: '${item.name} disparaît de la liste.',
            oui: 'Supprimer l’équipe',
          )
        : await showDialog<bool>(
              context: context,
              builder: (dialogContext) => PfDialogue(
                scrollable: true,
                title: const Text('Supprimer cette équipe\u00A0?'),
                content: Text(
                  '«\u00A0${item.name}\u00A0» ne pourra être supprimée que si elle n’est '
                  'liée à aucun match actuel ou historique.',
                ),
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
            ) ??
            false;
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
      if (used && NouveauDesign.actif) {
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
    if (NouveauDesign.actif) return _nuit(items);
    return Scaffold(
      appBar: widget.embedded
          ? null
          : PfAppBar(title: const Text('Équipes & stades')),
      floatingActionButton: FloatingActionButton.extended(
        // Deux boutons « Ajouter » coexistent dans les onglets : sans cela,
        // leur transition d'écran porte le même nom.
        heroTag: null,
        onPressed: _saving ? null : () => _openEditor(),
        label: const Text('Ajouter'),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
          children: [
            TextField(
              controller: _searchController,
              enabled: !_saving,
              decoration: const InputDecoration(
                labelText: 'Rechercher',
                prefixIcon: Icon(Icons.search_outlined),
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Padding(
                padding: EdgeInsets.only(top: 48),
                child: Center(child: PfProgressIndicator()),
              )
            else if (_error != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(_error!),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _load,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                ),
              )
            else if (items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('Aucune équipe trouvée.'),
                ),
              )
            else
              ...items.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      title: Text(
                        item.name,
                        style: const TextStyle(fontWeight: FontWeight.w400),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.stadiumName ?? 'Stade non renseigné',
                              style: TextStyle(
                                fontWeight: FontWeight.w400,
                                color: item.stadiumName == null
                                    ? Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant
                                    : null,
                              ),
                            ),
                            if (item.address != null) ...[
                              const SizedBox(height: 2),
                              Text(item.address!),
                            ] else ...[
                              const SizedBox(height: 2),
                              Text(
                                'Adresse non renseignée',
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        // Nom propre à la ligne : sinon le lecteur d'écran
                        // annonce « Afficher le menu » sur chaque équipe.
                        tooltip: 'Actions pour ${item.name}',
                        enabled: !_saving,
                        onSelected: (value) {
                          if (value == 'edit') _openEditor(item);
                          if (value == 'delete') _delete(item);
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: 'edit',
                            child: PfMenuItemLabel(
                                icon: Icons.edit_outlined, label: 'Modifier'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: PfMenuItemLabel(
                                icon: Icons.delete_outlined,
                                label: 'Supprimer'),
                          ),
                        ],
                      ),
                      // Pas « bouton » : la ligne en contient un autre, qu'un
                      // lecteur d'écran ne lirait plus.
                      internalAddSemanticForOnTap: false,
                      onTap: _saving ? null : () => _openEditor(item),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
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
    if (NouveauDesign.actif) return _nuit();
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.item == null ? 'Nouvelle équipe' : 'Modifier l’équipe',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w400),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                autofocus: widget.item == null,
                textCapitalization: TextCapitalization.words,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Équipe',
                ),
                validator: (raw) {
                  final value = raw?.trim() ?? '';
                  if (value.length < 2) return 'Nom trop court';
                  if (value.length > 120) return '120 caractères maximum';
                  return null;
                },
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _stadiumController,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Stade / terrain actuel',
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _addressController,
                textCapitalization: TextCapitalization.words,
                keyboardType: TextInputType.multiline,
                minLines: 2,
                maxLines: null,
                maxLength: 300,
                decoration: const InputDecoration(
                  labelText: 'Adresse',
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: _enregistre,
                child: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      ),
    );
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
