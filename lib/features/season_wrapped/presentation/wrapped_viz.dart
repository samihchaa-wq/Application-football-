import 'package:flutter/material.dart';
import 'package:petit_filet/features/season_wrapped/presentation/wrapped_theme.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

/// Un joueur : sa photo si elle existe, sinon ses initiales, dans un cercle
/// cerclé de la couleur de l'écran.
class WrappedPhoto extends StatelessWidget {
  const WrappedPhoto({
    super.key,
    required this.name,
    required this.skin,
    required this.photoUrl,
    this.size = 84,
    this.isGoalkeeper = false,
  });

  final String name;

  /// Un gardien porte le maillot gardien du club, pas celui des joueurs.
  final bool isGoalkeeper;
  final String? photoUrl;
  final WrappedSkin skin;
  final double size;

  /// Vrai quand il y a de quoi afficher : une photo, ou au moins un nom pour
  /// en tirer les initiales.
  static bool shows(String? name) => name != null && name.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    if (!shows(name)) return const SizedBox.shrink();
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * .04),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: skin.text.withValues(alpha: .18),
        border: Border.all(color: skin.text, width: size * .03),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF000000).withValues(alpha: .25),
            blurRadius: size * .25,
            offset: Offset(0, size * .08),
          ),
        ],
      ),
      child: ClipOval(
        child: PlayerAvatar(
          photoUrl: photoUrl,
          name: name,
          isGoalkeeper: isGoalkeeper,
          size: size * .92,
          fallbackScale: 1,
        ),
      ),
    );
  }
}
