import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_secondary_tabs.dart';
import 'package:petit_filet/features/admin/presentation/club_venues_page.dart';
import 'package:petit_filet/features/admin/presentation/opponent_stadium_library_page.dart';

enum TeamsStadiumsTab { teams, venues }

/// « Équipes et stades » : les équipes adverses et les stades du club sur un
/// même écran, avec deux onglets au lieu de deux pages.
class ClubTeamsStadiumsPage extends StatefulWidget {
  const ClubTeamsStadiumsPage({
    super.key,
    this.initialTab = TeamsStadiumsTab.teams,
  });

  final TeamsStadiumsTab initialTab;

  /// Onglet demandé par le lien `?onglet=stades`.
  static TeamsStadiumsTab tabFrom(String? value) =>
      value == 'stades' ? TeamsStadiumsTab.venues : TeamsStadiumsTab.teams;

  @override
  State<ClubTeamsStadiumsPage> createState() => _ClubTeamsStadiumsPageState();
}

class _ClubTeamsStadiumsPageState extends State<ClubTeamsStadiumsPage> {
  late TeamsStadiumsTab _tab = widget.initialTab;

  /// Chaque onglet a son bouton en bas : il dessine donc toute la page.
  Widget _nuit() {
    final onglets = NuitOnglets<TeamsStadiumsTab>(
      nom: 'Équipes ou stades',
      choix: const [
        (TeamsStadiumsTab.teams, 'Équipes adverses'),
        (TeamsStadiumsTab.venues, 'Stades'),
      ],
      valeur: _tab,
      onChange: (v) => setState(() => _tab = v),
    );
    return IndexedStack(
      index: _tab.index,
      children: [
        OpponentStadiumLibraryPage(embedded: true, onglets: onglets),
        ClubVenuesPage(embedded: true, onglets: onglets),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (NouveauDesign.actif) return _nuit();
    return Scaffold(
      appBar: PfAppBar(title: const Text('Équipes et stades')),
      body: Column(
        children: [
          PfSecondaryTabs<TeamsStadiumsTab>(
            segments: const [
              ButtonSegment(
                value: TeamsStadiumsTab.teams,
                label: Text('Équipes adverses'),
              ),
              ButtonSegment(
                value: TeamsStadiumsTab.venues,
                label: Text('Stades'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (value) => setState(() => _tab = value.first),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab.index,
              children: const [
                OpponentStadiumLibraryPage(embedded: true),
                ClubVenuesPage(embedded: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
