import 'package:petit_filet/core/widgets/joueur_glisse.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/pf_tap_target.dart';
import 'package:petit_filet/core/club/club_rules.dart';

import 'dart:async';

import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/match_kit_snapshot.dart';
import 'package:petit_filet/core/sync/shared_data_sync.dart';
import 'package:petit_filet/core/theme/app_spacing.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/match_window.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:petit_filet/core/widgets/drag_auto_scroll.dart';
import 'package:petit_filet/core/widgets/pf_empty_state.dart';
import 'package:petit_filet/core/widgets/pf_error_retry.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/match_sheet_top_row.dart';
import 'package:petit_filet/features/match_live/presentation/match_live_tab.dart';
import 'package:petit_filet/features/matches/data/match_info_repository.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/matches/presentation/widgets/match_info_tab.dart';
import 'package:petit_filet/features/matches/presentation/widgets/upcoming_match_fixture_header.dart';
import 'package:petit_filet/features/predictions/presentation/widgets/inline_match_prediction_card.dart';
import 'package:petit_filet/features/sports_management/data/guest_players_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_availability_board_repository.dart';
import 'package:petit_filet/features/sports_management/data/match_composition_repository.dart';
import 'package:petit_filet/features/sports_management/data/player_identity_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_match_finalization_repository.dart';
import 'package:petit_filet/features/sports_management/data/sport_waitlist_repository.dart';
import 'package:petit_filet/features/sports_management/domain/admin_match_selection.dart';
import 'package:petit_filet/features/sports_management/domain/availability_reminder_models.dart';
import 'package:petit_filet/features/sports_management/domain/composition_publication_rules.dart';
import 'package:petit_filet/features/sports_management/domain/composition_simulation.dart';
import 'package:petit_filet/features/sports_management/domain/effectif_validation_rules.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/formation_assignment.dart';
import 'package:petit_filet/features/sports_management/domain/formation_display.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/domain/player_position_history.dart';
import 'package:petit_filet/features/sports_management/domain/player_position_profiles.dart';
import 'package:petit_filet/features/sports_management/domain/sport_match_finalization.dart';
import 'package:petit_filet/features/sports_management/domain/sport_waitlist_models.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/compo_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_presentation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/effectif_avatar_grid.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/effectif_groupe_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/formation_pitch_editor.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/internal_team_composition_view.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_composition_video.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/stadium_video.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

part 'admin_squad_plan_page_state.dart';
part 'admin_squad_plan_page_effectif.dart';
part 'admin_squad_plan_effectif_roster.dart';
part 'admin_squad_plan_effectif_nuit.dart';
part 'admin_squad_plan_page_composition.dart';
part 'admin_squad_plan_page_widgets.dart';

enum _AdminStep { info, effectif, composition, live, prediction }

class AdminSquadPlanPage extends ConsumerStatefulWidget {
  const AdminSquadPlanPage({
    super.key,
    this.initialMatchId,
    this.initialStep,
    this.showPredictionStep = false,
    this.fromNotification = false,
  });

  final String? initialMatchId;
  final String? initialStep;
  final bool showPredictionStep;

  /// Ouvert depuis la notification de la compo : sa vidéo se lance, sauf
  /// pour l'admin qui l'a publiée depuis ce téléphone.
  final bool fromNotification;

  @override
  ConsumerState<AdminSquadPlanPage> createState() => _AdminSquadPlanPageState();
}
