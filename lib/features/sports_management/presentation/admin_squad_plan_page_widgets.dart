part of 'admin_squad_plan_page.dart';

class _EffectifTapSelection {
  _EffectifTapSelection._();

  static Object? _owner;
  static String? _matchId;
  static final ValueNotifier<ConvocationPlayer?> selectedPlayer =
      ValueNotifier<ConvocationPlayer?>(null);

  static ConvocationPlayer? selectedFor({
    required Object owner,
    required String? matchId,
  }) {
    if (!identical(_owner, owner) || _matchId != matchId) return null;
    return selectedPlayer.value;
  }

  static void toggle({
    required Object owner,
    required String? matchId,
    required ConvocationPlayer player,
  }) {
    final current = selectedFor(owner: owner, matchId: matchId);
    if (current?.participantId == player.participantId) {
      clear();
      return;
    }
    _owner = owner;
    _matchId = matchId;
    selectedPlayer.value = player;
  }

  static void clear() {
    _owner = null;
    _matchId = null;
    if (selectedPlayer.value != null) selectedPlayer.value = null;
  }
}

class _GuestInput {
  const _GuestInput(this.firstName, this.lastName, this.goalkeeper);

  final String firstName;
  final String lastName;
  final bool goalkeeper;
}
