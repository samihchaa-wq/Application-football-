import 'package:flutter/material.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';

/// D'où on regarde l'avatar. Le nom de chaque vue est celui du dessin.
enum VueAvatar {
  /// En pied sur l'herbe : il jongle à son niveau.
  corps,
  face,
  yeux,
  sourcils,
  nez,
  bouche,
  oreilles,
  cheveux,
  barbe,
  lunettes,
}

/// Ce que reçoit le dessin.
Map<String, Object?> etatDuDessin(
  Avatar avatar, {
  required VueAvatar vue,
  required int niveau,
  required bool gardien,
}) {
  final kit = JerseyOption.france.kit;
  return {
    'avatar': avatar.versDessin(),
    'kit': [
      colorToHex(gardien ? kit.goalkeeperBody : kit.body).toLowerCase(),
      colorToHex(gardien ? kit.goalkeeperTrim : kit.trim).toLowerCase(),
      (gardien ? kit.goalkeeperPattern : kit.pattern).index,
    ],
    'gardien': gardien,
    // Le dessin compte de 1 à 5.
    'niveau': niveau.clamp(0, 4) + 1,
    'vue': vue.name,
  };
}

/// Sans 3D : les choix marchent, on ne voit juste pas le résultat.
class AvatarSansDessin extends StatelessWidget {
  const AvatarSansDessin({super.key});

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: 240,
          child: Column(
            children: [
              const Icon(
                NuitIcones.personne,
                size: 96,
                color: NuitCouleurs.gris,
              ),
              const SizedBox(height: NuitMesures.espace),
              Text(
                'L’aperçu ne s’affiche pas sur cet appareil.',
                textAlign: TextAlign.center,
                style: NuitTexte.petit.enGris,
              ),
            ],
          ),
        ),
      );
}
