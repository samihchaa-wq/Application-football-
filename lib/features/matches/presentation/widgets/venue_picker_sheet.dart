import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';

/// Feuille « Autre stade » : liste des stades connus du club, avec recherche.
/// Un « + » (administrateur) permet d'en ajouter un nouveau.
///
/// Renvoie le stade choisi, ou null si la personne ferme la feuille.
Future<ClubVenue?> showVenuePickerSheet({
  required BuildContext context,
  required List<ClubVenue> venues,
  required Future<ClubVenue> Function(String name, String address)? onAdd,
}) {
  if (NouveauDesign.actif) {
    final tries = [...venues]..sort((a, b) => compareNames(a.name, b.name));
    return nuitListe<ClubVenue>(
      context,
      titre: 'Choisir un stade',
      vide: 'Aucun stade trouvé.',
      choix: [for (final v in tries) NuitChoixListe(v, v.name, v.address)],
      ajoute: onAdd == null
          ? null
          : (context, saisi) async {
              // Un stade n'a de sens qu'avec son adresse : on la demande.
              final draft = await showVenueForm(context, name: saisi);
              if (draft == null) return null;
              try {
                return await onAdd(draft.name, draft.address);
              } catch (_) {
                if (context.mounted) {
                  await showDialog<void>(
                    context: context,
                    builder: (context) => NuitBoite(
                      titre: 'Impossible d’enregistrer ce stade',
                      bas: NuitBouton.noir(
                        'Fermer',
                        onTap: () => Navigator.pop(context),
                      ),
                    ),
                  );
                }
                return null;
              }
            },
    );
  }
  return showModalBottomSheet<ClubVenue>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _VenuePickerSheet(venues: venues, onAdd: onAdd),
  );
}

class _VenuePickerSheet extends StatefulWidget {
  const _VenuePickerSheet({required this.venues, required this.onAdd});

  final List<ClubVenue> venues;
  final Future<ClubVenue> Function(String name, String address)? onAdd;

  @override
  State<_VenuePickerSheet> createState() => _VenuePickerSheetState();
}

class _VenuePickerSheetState extends State<_VenuePickerSheet> {
  String _query = '';

  Future<void> _add() async {
    final onAdd = widget.onAdd;
    if (onAdd == null) return;
    final draft = await showDialog<({String name, String address})>(
      context: context,
      builder: (context) => const VenueFormDialog(),
    );
    if (draft == null || !mounted) return;
    try {
      final venue = await onAdd(draft.name, draft.address);
      if (mounted) closeWindow(context, venue);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’enregistrer ce stade.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = widget.venues.where((v) => v.matches(_query)).toList();
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(
              'Choisir un stade',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            trailing: widget.onAdd == null
                ? null
                : IconButton(
                    key: const Key('venue-add'),
                    tooltip: 'Ajouter un stade',
                    icon: const Icon(Icons.add),
                    onPressed: _add,
                  ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              key: const Key('venue-search'),
              decoration: const InputDecoration(
                labelText: 'Rechercher',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Flexible(
            child: shown.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Aucun stade connu.'),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: shown.length,
                    itemBuilder: (context, index) {
                      final venue = shown[index];
                      return ListTile(
                        leading: const Icon(Icons.stadium_outlined),
                        title: Text(venue.name),
                        subtitle: Text(venue.address),
                        onTap: () => Navigator.of(context).pop(venue),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Ouvre la saisie d'un stade. [taken] : les noms déjà pris ; [onDelete] :
/// la personne a touché « Supprimer le stade » (nouveau design seulement).
Future<({String name, String address})?> showVenueForm(
  BuildContext context, {
  ClubVenue? initial,
  String? name,
  List<String> taken = const [],
  VoidCallback? onDelete,
}) {
  final form = VenueFormDialog(
    initial: initial,
    name: name,
    taken: taken,
    onDelete: onDelete,
  );
  return NouveauDesign.actif
      ? nuitFeuilleLibre(context, contenu: (_) => form)
      : showDialog(context: context, builder: (_) => form);
}

/// Fenêtre nom + adresse (les deux obligatoires) pour créer ou modifier un
/// stade. Renvoie le nom et l'adresse saisis, ou null si on annule.
class VenueFormDialog extends StatefulWidget {
  const VenueFormDialog({
    super.key,
    this.initial,
    this.name,
    this.taken = const [],
    this.onDelete,
  });

  final ClubVenue? initial;

  /// Le nom déjà écrit, pour un nouveau stade.
  final String? name;
  final List<String> taken;
  final VoidCallback? onDelete;

  @override
  State<VenueFormDialog> createState() => _VenueFormDialogState();
}

class _VenueFormDialogState extends State<VenueFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name =
      TextEditingController(text: widget.initial?.name ?? widget.name);
  late final _address = TextEditingController(text: widget.initial?.address);

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  void _enregistre() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      (name: _name.text.trim(), address: _address.text.trim()),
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
                widget.initial == null ? 'Nouveau stade' : 'Modifier le stade',
                style: NuitTexte.grand,
              ),
            ),
            const SizedBox(height: 14),
            NuitChamp(
              champKey: const Key('venue-name'),
              nom: 'Nom du stade',
              controleur: _name,
              max: 120,
              autofocus: widget.initial == null && widget.name == null,
              action: TextInputAction.next,
              majuscules: TextCapitalization.words,
              validateur: (v) {
                final nom = (v ?? '').trim();
                if (nom.isEmpty) return 'Nom obligatoire';
                return widget.taken.any((n) => nameKey(n) == nameKey(nom))
                    ? 'Ce stade existe déjà.'
                    : null;
              },
            ),
            const SizedBox(height: 14),
            NuitAdresse(
              champKey: const Key('venue-address'),
              nom: 'Adresse',
              controleur: _address,
              validateur: (v) =>
                  (v ?? '').trim().isEmpty ? 'Adresse obligatoire' : null,
            ),
            const SizedBox(height: 20),
            NuitDuo(
              NuitBouton.noir('Annuler', onTap: () => Navigator.pop(context)),
              NuitBouton.rouge('Enregistrer', onTap: _enregistre),
            ),
            if (widget.initial != null && widget.onDelete != null) ...[
              const SizedBox(height: 10),
              NuitBouton.noir(
                'Supprimer le stade',
                onTap: () {
                  widget.onDelete!();
                  Navigator.pop(context);
                },
              ),
            ],
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    return PfDialogue(
      scrollable: true,
      title:
          Text(widget.initial == null ? 'Nouveau stade' : 'Modifier le stade'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              key: const Key('venue-name'),
              controller: _name,
              maxLength: 120,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Nom du stade'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Nom obligatoire' : null,
            ),
            TextFormField(
              key: const Key('venue-address'),
              controller: _address,
              maxLength: 300,
              minLines: 2,
              maxLines: 3,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Adresse'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Adresse obligatoire' : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _enregistre,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
