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

/// Deux joueurs réunis dans une seule gélule : chacun sa moitié, séparés par
/// un trait fin, sous un même cadre. Remplace deux cercles qui se chevauchaient.
class WrappedDuoPhotos extends StatelessWidget {
  const WrappedDuoPhotos({
    super.key,
    required this.skin,
    required this.leftName,
    required this.leftPhotoUrl,
    required this.rightName,
    required this.rightPhotoUrl,
    this.leftIsGoalkeeper = false,
  });

  final WrappedSkin skin;
  final String leftName;
  final String? leftPhotoUrl;
  final bool leftIsGoalkeeper;
  final String rightName;
  final String? rightPhotoUrl;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.isFinite
            ? constraints.maxWidth.clamp(0.0, 320.0)
            : 320.0;
        final height = width / 2;
        final frame = height * .03;
        final inner = height - frame * 2;
        Widget half(String name, String? url, bool goalkeeper) => Expanded(
              child: ClipRect(
                child: Center(
                  child: PlayerAvatar(
                    photoUrl: url,
                    name: name,
                    isGoalkeeper: goalkeeper,
                    size: inner,
                    fallbackScale: 1,
                  ),
                ),
              ),
            );
        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: width,
            height: height,
            padding: EdgeInsets.all(frame),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(height),
              color: skin.text.withValues(alpha: .18),
              border: Border.all(color: skin.text, width: frame),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF000000).withValues(alpha: .25),
                  blurRadius: height * .25,
                  offset: Offset(0, height * .08),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(height),
              child: Row(
                children: [
                  half(leftName, leftPhotoUrl, leftIsGoalkeeper),
                  Container(width: frame, color: skin.text),
                  half(rightName, rightPhotoUrl, false),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
