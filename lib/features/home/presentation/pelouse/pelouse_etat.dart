import 'package:flutter/foundation.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/domain/avatar_ancien.dart';

/// Un joueur sur la pelouse de l'accueil.
@immutable
class PelouseJoueur {
  const PelouseJoueur({
    required this.id,
    required this.nom,
    this.avatar = Avatar.base,
    this.niveau = 0,
    this.gardien = false,
    this.attend = false,
    this.moi = false,
  });

  final String id;
  final String nom;
  final Avatar avatar;
  final int niveau;
  final bool gardien;

  /// Sur la liste d'attente : au bord, en chasuble.
  final bool attend;
  final bool moi;

  Map<String, Object> toJson() => {
        'id': id,
        'nom': nom,
        ...ancienDessin(avatar),
        'niv': niveau,
        'gb': gardien,
        'att': attend,
        'toi': moi,
      };
}

enum PelouseScene {
  /// Personne : le traceur de lignes, la tondeuse, ou un message.
  vide,

  /// Les joueurs jonglent autour de la date.
  cercle,

  /// Le match : le ballon fait le tour du cercle.
  horloge,
}

/// Ce que montre la pelouse. Le texte est peint sur l'herbe.
@immutable
class PelouseEtat {
  const PelouseEtat({
    required this.scene,
    this.match = '',
    this.haut = '',
    this.texte = '',
    this.bas = '',
    this.trace,
    this.tond = false,
    this.large = false,
    this.trait = 1,
    this.charge = false,
    this.arrose = false,
    this.places = 16,
    this.joueurs = const [],
    this.coach,
    this.maillot,
    this.score,
    this.chrono,
    this.marche = false,
    this.duree = 90,
    this.but,
    this.solo = false,
  });

  /// « Mon avatar » : [joueur] jongle seul, vu de près.
  PelouseEtat.solo(PelouseJoueur joueur, {required this.maillot})
      : scene = PelouseScene.cercle,
        match = '',
        haut = '',
        texte = '',
        bas = '',
        trace = null,
        tond = false,
        large = false,
        trait = 0,
        charge = false,
        arrose = false,
        places = 1,
        joueurs = [joueur],
        coach = null,
        score = null,
        chrono = null,
        marche = false,
        duree = 90,
        but = null,
        solo = true;

  final PelouseScene scene;
  final String match;

  /// Au-dessus : le jour et la date, sur deux lignes ; ou où en est le match.
  final String haut;

  /// Au milieu, en grand : l'heure, ou le score.
  final String texte;

  /// Dessous. Vide, ou le chrono quand [chrono] est donné.
  final String bas;

  /// Les réponses ne sont pas ouvertes : la part du cercle déjà tracée.
  final double? trace;

  /// Aucun match en vue : le jardinier tond.
  final bool tond;

  /// Tout le terrain, pour un club tout neuf ; [trait] : ce qui est tracé.
  final bool large;
  final double trait;
  final bool charge;
  final bool arrose;

  final int places;
  final List<PelouseJoueur> joueurs;

  /// Le prénom du coach, s'il s'est mis présent.
  final String? coach;
  final ClubKit? maillot;

  /// Notre score, puis celui d'en face.
  final (int, int)? score;

  /// Les secondes jouées ; [marche] : le chrono tourne.
  final int? chrono;
  final bool marche;

  /// La durée du match, en minutes : un tour de cercle.
  final int duree;

  /// Le dernier but, tel qu'on l'annonce : « Prénom, 24ᵉ minute ».
  final String? but;

  /// Un seul joueur, de près : voir [PelouseEtat.solo].
  final bool solo;

  static List<Object> _tenue(ClubKit? k, {required bool gardien}) => k == null
      ? (gardien ? ['#ffc21f', '#1d2622', 0] : ['#d71932', '#ffffff', 0])
      : [
          colorToHex(gardien ? k.goalkeeperBody : k.body).toLowerCase(),
          colorToHex(gardien ? k.goalkeeperTrim : k.trim).toLowerCase(),
          (gardien ? k.goalkeeperPattern : k.pattern).index,
        ];

  Map<String, Object?> toJson() => {
        'scene': scene.name,
        'match': match,
        'ha': haut,
        'txt': texte,
        'hb': chrono != null && marche ? 'chrono' : bas,
        if (trace != null) 'trace': trace,
        if (solo) 'solo': 1,
        if (tond) 'tond': 1,
        if (large) 'large': 1,
        'trait': trait,
        if (charge) 'charge': true,
        if (arrose) 'eau': 1,
        'places': places,
        'joueurs': [for (final j in joueurs) j.toJson()],
        'coach': coach,
        'kit': {
          'j': _tenue(maillot, gardien: false),
          'g': _tenue(maillot, gardien: true),
        },
        if (score != null) 'sc': [score!.$1, score!.$2],
        if (chrono != null) 'chrono': chrono,
        'marche': marche,
        'duree': duree * 60,
        if (but != null) 'but': {'dit': but},
      };
}
