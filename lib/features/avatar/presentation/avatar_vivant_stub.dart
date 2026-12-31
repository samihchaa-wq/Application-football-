import 'package:flutter/material.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/avatar_vivant_etat.dart';

class AvatarVivant extends StatelessWidget {
  const AvatarVivant({
    required this.avatar,
    required this.vue,
    required this.niveau,
    this.gardien = false,
    super.key,
  });

  final Avatar avatar;
  final VueAvatar vue;

  /// Son niveau de jonglage, de 0 à 4.
  final int niveau;
  final bool gardien;

  @override
  Widget build(BuildContext context) => const AvatarSansDessin();
}
