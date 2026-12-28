import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_form_nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petit_filet/core/theme/pf_button_styles.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/matches/data/matches_repository.dart';
import 'package:petit_filet/features/matches/domain/club_venue.dart';
import 'package:petit_filet/features/matches/presentation/widgets/venue_picker_sheet.dart';

/// Gestion des stades connus du club (administrateurs) : ajouter, modifier,
/// supprimer. Les matchs et adversaires gardent leur adresse en texte, donc
/// modifier ou supprimer un stade ne change jamais l'existant.
class ClubVenuesPage extends ConsumerStatefulWidget {
  const ClubVenuesPage({super.key, this.embedded = false, this.onglets});

  /// Dans l'écran « Équipes et stades » : pas de barre de titre propre.
  final bool embedded;

  /// Nouveau design : les onglets de cet écran, en haut de la page.
  final Widget? onglets;

  @override
  ConsumerState<ClubVenuesPage> createState() => _ClubVenuesPageState();
}

class _ClubVenuesPageState extends ConsumerState<ClubVenuesPage> {
  List<ClubVenue> _venues = const [];
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String _query = '';
  late final TextEditingController _recherche = TextEditingController()
    ..addListener(() => setState(() => _query = _recherche.text));

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final venues =
          await ref.read(matchesRepositoryProvider).fetchClubVenues();
      if (!mounted) return;
      setState(() {
        _venues = venues;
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

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _saving = true);
    try {
      await action();
      await _load();
      if (!mounted) return;
      return nuitMot(context, done);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(humanizeError(error))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit([ClubVenue? venue]) async {
    var supprime = false;
    final draft = await showVenueForm(
      context,
      initial: venue,
      taken: [
        for (final v in _venues)
          if (v.id != venue?.id) v.name,
      ],
      onDelete: () => supprime = true,
    );
    if (!mounted) return;
    if (supprime) return _delete(venue!);
    if (draft == null) return;
    final repository = ref.read(matchesRepositoryProvider);
    await _run(
      () async {
        if (venue == null) {
          await repository.addClubVenue(
            name: draft.name,
            address: draft.address,
          );
        } else {
          await repository.updateClubVenue(
            id: venue.id,
            name: draft.name,
            address: draft.address,
          );
        }
      },
      venue == null ? 'Stade ajouté.' : 'Stade mis à jour.',
    );
  }

  Future<void> _delete(ClubVenue venue) async {
    final confirmed = await nuitQuestion(
      context,
      titre: 'Supprimer ce stade\u00A0?',
      texte: '${venue.name} disparaît de la liste. Les matchs déjà créés '
          'gardent leur adresse.',
      oui: 'Supprimer le stade',
    );
    if (!confirmed || !mounted) return;
    await _run(
      () => ref.read(matchesRepositoryProvider).deleteClubVenue(venue.id),
      'Stade supprimé.',
    );
  }

  Widget _nuit(List<ClubVenue> shown) => NuitPage(
        titre: widget.embedded ? 'Équipes et stades' : 'Stades',
        surTire: _load,
        bas: NuitBouton.rouge(
          'Ajouter un stade',
          key: const Key('venues-add'),
          occupe: _saving,
          onTap: _loading || _error != null ? null : () => _edit(),
        ),
        enfants: [
          if (widget.onglets != null) widget.onglets!,
          if (_loading)
            const NuitSeule.attend()
          else if (_error != null)
            NuitSeule(
              ton: NuitTon.clair,
              icone: NuitIcones.sansReseau,
              titre: 'Chargement impossible',
              texte: _error,
              bouton: NuitBouton.noir('Réessayer', onTap: _load),
            )
          else if (_venues.isEmpty)
            const NuitSeule(
              ton: NuitTon.clair,
              icone: NuitIcones.stade,
              titre: 'Aucun stade enregistré',
              texte: 'Ajoute les stades où vous jouez souvent.',
            )
          else ...[
            NuitRecherche(controleur: _recherche, actif: !_saving),
            if (shown.isEmpty)
              const NuitBulle(
                interieur: NuitBulle.dans,
                child: Text('Aucun stade trouvé.'),
              )
            else
              NuitBulle(
                titre: AppFormats.counted(shown.length, 'stade'),
                child: NuitLignes([
                  for (final venue in shown)
                    NuitLigne(
                      nom: venue.name,
                      dit: venue.address,
                      onTap: _saving ? null : () => _edit(venue),
                      chevron: true,
                    ),
                ]),
              ),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final shown = _venues.where((v) => v.matches(_query)).toList();
    shown.sort((a, b) => compareNames(a.name, b.name));
    return _nuit(shown);
  }
}
