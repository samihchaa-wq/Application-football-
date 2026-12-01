import 'package:flutter/material.dart';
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
      builder: (context) => const _NewVenueDialog(),
    );
    if (draft == null || !mounted) return;
    try {
      final venue = await onAdd(draft.name, draft.address);
      if (mounted) Navigator.of(context).pop(venue);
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

class _NewVenueDialog extends StatefulWidget {
  const _NewVenueDialog();

  @override
  State<_NewVenueDialog> createState() => _NewVenueDialogState();
}

class _NewVenueDialogState extends State<_NewVenueDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouveau stade'),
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
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) return;
            Navigator.of(context).pop(
              (name: _name.text.trim(), address: _address.text.trim()),
            );
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
