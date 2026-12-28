import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:flutter/material.dart';

Future<PlayerPhotoMode?> choosePlayerPhotoMode(
  BuildContext context, {
  PlayerPhotoMode current = PlayerPhotoMode.player,
}) {
  return nuitFeuille<PlayerPhotoMode>(
    context,
    titre: 'Photo du joueur',
    contenu: (context) => NuitLignesFeuille([
      NuitLigne(
        icone: NuitIcones.photo,
        nom: 'Mettre une image avec fond',
        dit: 'Elle s’affiche telle quelle, dans un rond.',
        onTap: () => Navigator.pop(context, PlayerPhotoMode.other),
      ),
      NuitLigne(
        icone: NuitIcones.maillot,
        nom: 'Mettre une image sans fond',
        dit: 'Le maillot du club se met par-dessus.',
        onTap: () => Navigator.pop(context, PlayerPhotoMode.player),
      ),
    ]),
    bas: (context) =>
        NuitBouton.noir('Fermer', onTap: () => Navigator.pop(context)),
  );
}
