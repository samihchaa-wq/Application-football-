import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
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
                label: Text('Stades du club'),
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
