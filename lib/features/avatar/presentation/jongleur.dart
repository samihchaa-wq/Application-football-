import 'package:flutter/material.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/visage_avatar.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_etat.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_simple.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';

/// L'avatar seul sur la pelouse de l'accueil : il jongle à son niveau.
/// Sans 3D, son image fixe en pied.
class Jongleur extends StatefulWidget {
  const Jongleur({
    required this.id,
    required this.avatar,
    required this.niveau,
    required this.hauteur,
    this.gardien = false,
    super.key,
  });

  final String id;
  final Avatar avatar;
  final int niveau;
  final double hauteur;
  final bool gardien;

  @override
  State<Jongleur> createState() => _JongleurState();
}

class _JongleurState extends State<Jongleur> {
  final _controleur = PelouseControleur();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: widget.hauteur,
        child: LayoutBuilder(
          builder: (context, c) => Pelouse(
            etat: PelouseEtat.solo(
              PelouseJoueur(
                id: widget.id,
                nom: '',
                avatar: widget.avatar,
                niveau: widget.niveau,
                gardien: widget.gardien,
                moi: true,
              ),
              maillot: JerseyOption.france.kit,
            ),
            zone: Offset.zero & Size(c.maxWidth, widget.hauteur),
            hauteur: widget.hauteur,
            controleur: _controleur,
            repli: Center(
              child: VisageAvatar(
                avatar: widget.avatar,
                hauteur: widget.hauteur,
                gardien: widget.gardien,
                entier: true,
              ),
            ),
          ),
        ),
      );
}
