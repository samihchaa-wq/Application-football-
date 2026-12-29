import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/widgets/joueur_glisse.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/drag_auto_scroll.dart';
import 'package:petit_filet/features/players/presentation/effectif_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/football_formation.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/noms_terrain_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/reperes_nuit.dart';

part 'terrain_nuit_choix.dart';
part 'terrain_nuit_live.dart';
part 'terrain_nuit_pelouse.dart';

/// Le terrain : la pelouse en pleine largeur, une photo et
/// un prénom par joueur, rien d'autre ; les remplaçants dessous ; et ce qu'on
/// choisit en bas de l'écran, sous le pouce.

/// Ce que montre un terrain, et ce qu'on peut y faire.
class EquipeNuit {
  const EquipeNuit({
    required this.places,
    required this.onze,
    required this.banc,
    this.fois = const {},
    this.derniers = const {},
    this.surPlace,
    this.surBanc,
    this.surJoueur,
    this.retirer = false,
    this.live,
  });

  /// Une équipe à lire : chacun là où il a été placé.
  EquipeNuit.lecture(
    List<MatchCompositionEntry> onze, {
    this.banc = const [],
    this.surJoueur,
    this.live,
  })  : places = [
          for (final e in onze)
            FootballFormationSlot(
              label: e.slotLabel ?? '',
              position: Offset(e.x ?? .5, e.y ?? .5),
            ),
        ],
        onze = {for (var i = 0; i < onze.length; i++) i: onze[i]},
        fois = const {},
        derniers = const {},
        surPlace = null,
        surBanc = null,
        retirer = false;

  final List<FootballFormationSlot> places;

  /// Le joueur de chaque place remplie.
  final Map<int, MatchCompositionEntry> onze;
  final List<MatchCompositionEntry> banc;

  /// Combien de matchs chacun a commencés sur le banc, et pour qui le dernier
  /// en fait partie.
  final Map<String, int> fois;
  final Set<String> derniers;

  /// Met un joueur à une place ; celui qui y était prend la sienne, ou va sur
  /// le banc. Rien : on ne fait que regarder.
  final void Function(MatchCompositionEntry, FootballFormationSlot)? surPlace;
  final ValueChanged<MatchCompositionEntry>? surBanc;

  /// Une équipe à lire : ouvre la fiche du joueur touché.
  final ValueChanged<MatchCompositionEntry>? surJoueur;

  /// Entre nous, à onze ou moins, il n'y a pas de banc : on retire.
  final bool retirer;

  /// L'équipe d'un match : ce qui s'ajoute autour des joueurs. Chacun peut
  /// jouer, et un changement passe par le serveur avant de se voir.
  final ReperesLive? live;

  bool get modifiable => surPlace != null;

  /// Il ne bouge plus tant que son changement n'est pas validé ou annulé.
  bool _attend(MatchCompositionEntry? e) =>
      e != null && (live?.attente.contains(e.participantId) ?? false);

  /// Le tour du premier repère d'un joueur : après le vol du score, ballons et
  /// chaussures tombent l'un après l'autre, le banc d'abord.
  int _tour(MatchCompositionEntry e) => [...banc, ...onze.values]
      .takeWhile((j) => j.participantId != e.participantId)
      .fold(1, (n, j) => n + (j.goals > 0 ? 1 : 0) + (j.assists > 0 ? 1 : 0));

  int? placeDe(String id) => onze.entries
      .where((e) => e.value.participantId == id)
      .map((e) => e.key)
      .firstOrNull;
}

/// Le terrain.
class TerrainNuit extends StatelessWidget {
  const TerrainNuit({
    required this.equipe,
    this.choix,
    this.terrainKey,
    this.petit = false,
    super.key,
  });

  final EquipeNuit equipe;

  /// Ce qui est touché. Obligatoire quand on peut modifier.
  final ChoixNuit? choix;
  final Key? terrainKey;

  /// Le terrain du Live et du match terminé, à côté du banc : les prénoms,
  /// plus gras et sur du noir, vont presque jusqu'au bord, et les lignes sont
  /// plus épaisses. Celui de la composition prend toute la largeur : tout y est
  /// plus léger, et rien ne touche la ligne de touche.
  final bool petit;

  /// Largeur sur hauteur.
  static const forme = .68;

  /// En pleine largeur, les joueurs de côté s'écartent de la ligne de touche,
  /// tous dans les mêmes proportions.
  static Offset surPelouse(Offset p, {bool petit = false}) =>
      petit ? p : Offset(.5 + (p.dx - .5) * .9, p.dy);

  /// La taille d'une photo : la plus grande où, dans tous les dispositifs,
  /// aucun nom ni aucun voisin ne couvre un visage. Un nom garde sa taille :
  /// sur un terrain étroit, il laisse moins de place aux photos.
  static double photo(double largeur) =>
      2.0 *
      math.min(largeur * .115 - 6.5, largeur * .0905).round().clamp(17, 32);

  /// Pendant la vidéo de la compo, c'est elle qui montre le terrain : celui
  /// de la page attend dessous.
  static final enFilm = ValueNotifier(false);

  /// Où s'écrit chaque prénom sur un terrain de cette taille.
  static Map<int, NomTerrain> noms(
    EquipeNuit equipe,
    Size t,
    TextScaler echelle, {
    bool petit = false,
  }) {
    final noms = {
      for (final MapEntry(key: i, value: e) in equipe.onze.entries)
        if (!e.isVacant)
          i: _nomDe(
            e,
            surPelouse(equipe.places[i].position, petit: petit)
                .scale(t.width, t.height),
            echelle,
            equipe.live,
            petit,
          ),
    };
    rangeNoms(
      noms.values.toList(),
      t,
      rayon: photo(t.width) / 2,
      marge: petit ? 5 : (t.width * .0488).round() + 1,
      seuls: equipe.live?.seuls ?? false,
    );
    return noms;
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: enFilm,
        builder: (context, film, child) =>
            Opacity(opacity: film ? 0 : 1, child: child),
        child: _terrain(PanDroit.hauteur(context)),
      );

  /// [haut] : la place sur un grand écran, où il se voit en entier.
  Widget _terrain(double? haut) => Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: haut == null ? 540 : haut * forme,
          ),
          child: AspectRatio(
            key: choix?.terrain,
            aspectRatio: forme,
            child: ClipRRect(
              key: terrainKey,
              borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  RepaintBoundary(
                    child: PelouseNuit(trait: petit ? .5 : .34),
                  ),
                  LayoutBuilder(
                    builder: (context, c) => choix == null
                        ? _joueurs(context, c.biggest)
                        : ListenableBuilder(
                            listenable: choix!,
                            builder: (context, _) =>
                                _joueurs(context, c.biggest),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _joueurs(BuildContext context, Size t) {
    final live = equipe.live;
    final seuls = live?.seuls ?? false;
    final p = photo(t.width);
    final choix = this.choix;
    final touche = choix?._indexTouche(equipe);
    final un = choix != null && choix.actif;
    final centres = [
      for (final s in equipe.places)
        surPelouse(s.position, petit: petit).scale(t.width, t.height),
    ];
    final echelle = MediaQuery.textScalerOf(context);
    // Celui qui est touché passe devant.
    final ordre = [...equipe.onze.keys]
      ..sort((a, b) => a == touche ? 1 : (b == touche ? -1 : a - b));
    final presents = [
      for (final i in ordre)
        if (!equipe.onze[i]!.isVacant) i,
    ];
    final noms = TerrainNuit.noms(equipe, t, echelle, petit: petit);
    final large = [t.width * .175, 44.0, p].reduce(math.max);
    final duree = NuitMouvement.dureeDe(context, _Vols.duree);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = 0; i < equipe.places.length; i++)
          if (equipe.onze[i] == null || equipe.onze[i]!.isVacant)
            if (equipe.modifiable || equipe.onze[i] != null)
              Positioned(
                key: ValueKey('place-$i-${equipe.places[i].label}'),
                left: centres[i].dx - 24,
                top: centres[i].dy - 24,
                width: 48,
                height: 48,
                child: _cible(
                  context,
                  equipe.places[i],
                  equipe.modifiable
                      ? _PlaceLibre(
                          poste: equipe.places[i].label,
                          choisie: touche == i,
                          vise: un && choix.joueur != null,
                          onTap: () => choix!.touchePlace(equipe, i),
                        )
                      : NomPerdu(taille: p),
                ),
              ),
        if (seuls)
          for (final i in presents)
            _nomSeul(context, i, noms[i]!, touche == i,
                un && choix.joueur != null, duree),
        if (!seuls)
          for (final i in presents)
            AnimatedPositioned(
              key: ValueKey('joueur-${equipe.onze[i]!.participantId}'),
              duration: duree,
              curve: _Vols.courbe,
              left: centres[i].dx - large / 2,
              top: centres[i].dy - p / 2,
              width: large,
              height: math.max(p, 44),
              child: _cible(
                context,
                equipe.places[i],
                _photo(context, i, p, touche == i, un && choix.joueur != null),
              ),
            ),
        if (!seuls)
          for (final i in presents)
            ...ReperesNuit.autour(
              equipe.onze[i]!,
              centres[i],
              p,
              tour: equipe._tour(equipe.onze[i]!),
              aDroite: noms[i]!.aDroite,
              // Une petite photo est au milieu d'une case de 44.
              baisse: (math.max(p, 44) - p) / 2,
            ),
        if (!seuls)
          for (final i in presents)
            AnimatedPositioned(
              key: ValueKey('nom-${equipe.onze[i]!.participantId}'),
              duration: duree,
              curve: _Vols.courbe,
              left: noms[i]!.place.left,
              top: noms[i]!.place.top,
              width: noms[i]!.place.width,
              height: noms[i]!.place.height,
              child: _CacheEnVol(
                choix: choix,
                id: equipe.onze[i]!.participantId,
                child: GestureDetector(
                  excludeFromSemantics: true,
                  onTap: _toucher(i),
                  child: NomSurPelouse(
                    equipe.onze[i]!.displayName.trim(),
                    deux: noms[i]!.surDeuxLignes,
                    choisi: touche == i,
                    petit: petit,
                    dore: equipe.onze[i]!.isMotm,
                    minutes: live?.minutes[equipe.onze[i]!.participantId],
                    couleur: live?.couleurs[equipe.onze[i]!.participantId],
                  ),
                ),
              ),
            ),
        for (final i in presents)
          if (live?.passages[equipe.onze[i]!.participantId] case final m?)
            AnimatedPositioned(
              key: ValueKey('passage-${equipe.onze[i]!.participantId}'),
              duration: duree,
              curve: _Vols.courbe,
              left: seuls
                  ? noms[i]!.place.center.dx - 40
                  : centres[i].dx +
                      5 +
                      math.min(0, t.width - 38 - centres[i].dx),
              top:
                  seuls ? noms[i]!.place.bottom + 2 : centres[i].dy - p / 2 - 6,
              width: seuls ? 80 : null,
              child: IgnorePointer(
                child: _CacheEnVol(
                  choix: choix,
                  id: equipe.onze[i]!.participantId,
                  child: Center(
                    widthFactor: 1,
                    heightFactor: 1,
                    child: PassageNuit(m.$1, m.$2),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  VoidCallback? _toucher(int i) => equipe.modifiable
      ? () => choix!.touchePlace(equipe, i)
      : equipe.surJoueur == null
          ? null
          : () => equipe.surJoueur!(equipe.onze[i]!);

  Widget _cible(
    BuildContext context,
    FootballFormationSlot place,
    Widget child,
  ) {
    if (!equipe.modifiable) return child;
    return DragTarget<MatchCompositionEntry>(
      onWillAcceptWithDetails: (d) =>
          equipe.live != null || d.data.canBeSelected,
      onAcceptWithDetails: (d) => choix!.depose(equipe, d.data, place),
      builder: (context, dessus, _) => AnimatedScale(
        scale: dessus.isEmpty ? 1 : 1.15,
        duration: const Duration(milliseconds: 150),
        child: child,
      ),
    );
  }

  Widget _photo(BuildContext context, int i, double p, bool choisi, bool vise) {
    final e = equipe.onze[i]!;
    final photo = Center(
      child: AnimatedScale(
        scale: choisi ? 1.1 : 1,
        duration: NuitMouvement.dureeDe(context),
        curve: NuitMouvement.ressort,
        child: PhotoNuit(
          entree: e,
          taille: p,
          petite: .86,
          gardien: equipe.places[i].label == 'GB' || e.wearsGoalkeeperKit,
          tour: (choisi || vise) && !equipe._attend(e),
          attente: equipe._attend(e),
        ),
      ),
    );
    final poste = equipe.places[i].label;
    final fois = equipe.fois[e.participantId] ?? 0;
    return _CaseVolante(
      choix: choix,
      entree: e,
      lieu: 'terrain',
      taille: p,
      petit: petit,
      child: _Deplacable(
        entree: equipe.modifiable && !equipe._attend(e) ? e : null,
        choix: choix,
        taille: p,
        petit: petit,
        child: Semantics(
          container: true,
          button: _toucher(i) != null,
          selected: choisi,
          label: [
            e.displayName.trim(),
            if (poste.isNotEmpty) poste,
            if (fois > 0)
              _ditFois(fois, equipe.derniers.contains(e.participantId)),
            ...ReperesNuit.dit(e),
            ...?equipe.live?._dit(e),
          ].join(', '),
          onTap: _toucher(i),
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toucher(i),
              child: photo,
            ),
          ),
        ),
      ),
    );
  }

  static final _taillesDeNom = <(String, double, bool, bool), (Size, Size?)>{};

  static NomTerrain _nomDe(
    MatchCompositionEntry e,
    Offset centre,
    TextScaler echelle,
    ReperesLive? live,
    bool petit,
  ) {
    final nom = e.displayName.trim();
    final seuls = live?.seuls ?? false;
    final minutes = live?.minutes[e.participantId];
    final (un, deux) = _taillesDeNom.putIfAbsent(
        ('$nom\u00A0${minutes ?? ''}', echelle.scale(15), seuls, petit), () {
      Size mesure(
        String t,
        double haut, {
        bool fin = true,
        double max = double.infinity,
      }) {
        final p = TextPainter(
          text: TextSpan(
            text: t,
            style: NomSurPelouse.style(haut, petit),
            children: NomSurPelouse.suite(fin ? minutes : null),
          ),
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.center,
          textScaler: echelle,
        )..layout(maxWidth: max);
        final s = Size(p.width.ceilToDouble(), p.height.ceilToDouble());
        p.dispose();
        return s;
      }

      final un = mesure(nom, seuls ? 24 : 19);
      final mots = RegExp(r'[^\s-]+-?').allMatches(nom).toList();
      Size? deux;
      if (mots.length > 1) {
        final h = seuls ? 17.0 : 16.0;
        final mot = [
          for (final m in mots) mesure(m[0]!, h, fin: m == mots.last).width,
        ].reduce(math.max);
        final s = mesure(nom, h, max: mot + 1);
        deux = Size(mot + (seuls ? 14 : 12), s.height + (seuls ? 5 : 3));
      }
      return (Size(un.width + 12, un.height), deux);
    });
    return NomTerrain(
      centre: centre,
      uneLigne: un,
      deuxLignes: deux,
      buts: ReperesNuit.largeur(e.goals),
      passes: ReperesNuit.largeur(e.assists),
      couronne: e.isMotm,
      passage: live?.passages[e.participantId] == null
          ? null
          : PassageNuit.taille(echelle),
    );
  }
}

String _ditFois(int fois, bool dernier) =>
    '$fois match${fois > 1 ? 's' : ''} commencé${fois > 1 ? 's' : ''} sur le '
    'banc${dernier ? ', dont le dernier' : ''}';

/// Le prénom, sur un fond léger. Jamais rétréci.
class NomSurPelouse extends StatelessWidget {
  const NomSurPelouse(
    this.nom, {
    required this.deux,
    this.choisi = false,
    this.minutes,
    this.couleur,
    this.seul = false,
    this.petit = false,
    this.dore = false,
    super.key,
  });

  final String nom;
  final bool deux;
  final bool choisi;

  /// Le temps passé sur le terrain, écrit à la suite.
  final String? minutes;
  final Color? couleur;

  /// Sans photo : le nom prend un peu plus de place.
  final bool seul;

  /// Sur le petit terrain du Live et du match terminé.
  final bool petit;

  /// L'homme du match.
  final bool dore;

  static Color fond(bool petit) =>
      petit ? NuitCouleurs.sol : const Color(0xD6091810);

  static TextStyle style(double haut, bool petit) =>
      (petit ? NuitTexte.petit.enDemi : NuitTexte.petit)
          .copyWith(height: haut / 15);

  /// Les minutes, quatre points après le prénom et sans le quitter.
  static List<InlineSpan> suite(String? minutes, {bool choisi = false}) => [
        if (minutes != null) ...[
          const TextSpan(
            text: '\u00A0',
            style: TextStyle(letterSpacing: 1.6),
          ),
          TextSpan(
            text: minutes,
            style: TextStyle(
              color: choisi ? null : NuitCouleurs.gris,
              fontWeight: NuitTexte.petit.fontWeight,
            ),
          ),
        ],
      ];

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: NuitMouvement.dureeDe(
          context,
          const Duration(milliseconds: 150),
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: choisi
              ? NuitCouleurs.rouge
              : dore
                  ? NuitCouleurs.or
                  : fond(petit),
          borderRadius: BorderRadius.circular(9),
        ),
        child: ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              text: nom,
              children: suite(minutes, choisi: choisi),
            ),
            textAlign: TextAlign.center,
            softWrap: deux,
            overflow: TextOverflow.visible,
            style: style(
              seul ? (deux ? 17 : 24) : (deux ? 16 : 19),
              petit,
            ).copyWith(
              color: choisi
                  ? null
                  : dore
                      ? NuitCouleurs.sol
                      : couleur,
            ),
          ),
        ),
      );
}

/// La photo d'un joueur, avec un tour blanc quand il est touché ou visé.
class PhotoNuit extends StatelessWidget {
  const PhotoNuit({
    required this.entree,
    required this.taille,
    required this.gardien,
    this.petite = 1,
    this.tour = false,
    this.attente = false,
    super.key,
  });

  final MatchCompositionEntry entree;
  final double taille;
  final bool gardien;

  /// Une photo ronde paraît plus grosse qu'une tête découpée : sur la pelouse
  /// elle est un peu plus petite.
  final double petite;
  final bool tour;

  /// Un changement pas encore validé : le tour est en pointillés.
  final bool attente;

  @override
  Widget build(BuildContext context) {
    final avatar = PlayerAvatar(
      photoUrl: entree.photoUrl,
      isGoalkeeper: gardien,
      size: taille,
      fallbackScale: petite,
    );
    if (attente) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          avatar,
          const Positioned(
            left: -5,
            top: -5,
            right: -5,
            bottom: -5,
            child: CustomPaint(
              painter: _RondPointille(fond: Colors.transparent, plein: false),
            ),
          ),
        ],
      );
    }
    if (!tour) return avatar;
    // Le tour suit la forme de la tête et du maillot : la même image, en
    // blanc et un peu plus grosse, dépasse derrière.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.dilate(radiusX: 2, radiusY: 2),
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            child: avatar,
          ),
        ),
        avatar,
      ],
    );
  }
}

/// Une place où personne ne joue encore.
class _PlaceLibre extends StatelessWidget {
  const _PlaceLibre({
    required this.poste,
    required this.choisie,
    required this.vise,
    required this.onTap,
  });

  final String poste;
  final bool choisie;
  final bool vise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: choisie,
        label: '$poste, poste libre',
        child: NuitAppui(
          onTap: onTap,
          rayon: 24,
          echelle: .92,
          child: ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.all(1),
              child: CustomPaint(
                painter: _RondPointille(
                  fond: choisie ? NuitCouleurs.rouge : const Color(0xFF1F6533),
                  plein: choisie || vise,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(
                          height: 13,
                          child: Icon(
                            NuitIcones.plus,
                            size: 16,
                            color: NuitCouleurs.encre,
                          ),
                        ),
                        Text(
                          poste,
                          style: NuitTexte.petit.enDemi.copyWith(height: 1),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Les remplaçants, sous le terrain.
class BancNuit extends StatelessWidget {
  const BancNuit({
    required this.equipe,
    this.choix,
    this.titre = 'Remplaçants',
    super.key,
  });

  final EquipeNuit equipe;
  final ChoixNuit? choix;
  final String titre;

  @override
  Widget build(BuildContext context) => choix == null
      ? _bulle(context)
      : ListenableBuilder(
          listenable: choix!,
          builder: (context, _) => _bulle(context),
        );

  Widget _bulle(BuildContext context) {
    final choix = this.choix;
    // Un joueur du terrain est touché : il peut venir ici.
    final vise = choix?.joueur != null &&
        equipe.placeDe(choix!.joueur!.participantId) != null;
    final comptes = [
      for (final e in equipe.banc)
        if ((equipe.fois[e.participantId] ?? 0) > 0) e.participantId,
    ];
    final contenu = AnimatedContainer(
      duration: NuitMouvement.dureeDe(
        context,
        const Duration(milliseconds: 200),
      ),
      margin: const EdgeInsets.fromLTRB(
        NuitMesures.espace,
        8,
        NuitMesures.espace,
        NuitMesures.espace,
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withValues(alpha: vise ? 1 : 0),
            spreadRadius: vise ? 3 : 0,
          ),
        ],
      ),
      child: NuitBulle(
        dehors: EdgeInsets.zero,
        interieur: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TitreBulleNuit(titre, equipe.banc.length, ecart: 2),
            if (equipe.banc.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 16),
                child: Text(
                  'Personne',
                  textAlign: TextAlign.center,
                  style: NuitTexte.texte.enGris,
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 9, 6, 10),
                child: GrilleNuit(
                  colonnes: 4,
                  min: 68,
                  ecart: 2,
                  cases: [for (final e in equipe.banc) _case(e)],
                ),
              ),
            if (comptes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 13),
                child: Wrap(
                  spacing: 17,
                  runSpacing: 3,
                  children: [
                    const _Legende('Matchs commencés sur le banc'),
                    if (comptes.any(equipe.derniers.contains))
                      const _Legende('dont le dernier', dernier: true),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    if (equipe.surBanc == null) return contenu;
    return DragTarget<MatchCompositionEntry>(
      onWillAcceptWithDetails: (d) =>
          equipe.placeDe(d.data.participantId) != null,
      onAcceptWithDetails: (d) => choix!.auBanc(equipe, d.data),
      builder: (context, _, __) => GestureDetector(
        onTap: () => choix!.toucheBanc(equipe),
        child: contenu,
      ),
    );
  }

  Widget _case(MatchCompositionEntry e) {
    final choisi =
        choix?.place == null && choix?.joueur?.participantId == e.participantId;
    return _CaseVolante(
      key: ValueKey('banc-${e.participantId}'),
      choix: choix,
      entree: e,
      lieu: 'banc',
      taille: 44,
      child: _Deplacable(
        entree: equipe.modifiable && e.canBeSelected ? e : null,
        choix: choix,
        taille: 44,
        child: JoueurBancNuit(
          entree: e,
          fois: equipe.fois[e.participantId] ?? 0,
          dernier: equipe.derniers.contains(e.participantId),
          choisi: choisi,
          grand: true,
          onTap: equipe.modifiable && e.canBeSelected
              ? () => choix!.toucheRemplacant(equipe, e)
              : null,
        ),
      ),
    );
  }
}

/// Le titre d'une bulle de joueurs, à la taille du texte, puis combien ils
/// sont.
class TitreBulleNuit extends StatelessWidget {
  const TitreBulleNuit(this.texte, this.nombre, {this.ecart = 4, super.key});

  final String texte;
  final int nombre;

  /// Entre les deux, en plus d'une espace.
  final double ecart;

  @override
  Widget build(BuildContext context) => Container(
        color: NuitTeinte.ardoise.bandeau,
        padding: const EdgeInsets.symmetric(
          horizontal: NuitMesures.marge,
          vertical: 8,
        ),
        child: Semantics(
          header: true,
          child: Text.rich(
            TextSpan(
              text: texte,
              children: [
                TextSpan(text: ' ', style: TextStyle(letterSpacing: ecart)),
                TextSpan(text: '$nombre'),
              ],
            ),
            style: NuitTexte.texte.enDemi.copyWith(height: 22 / 18),
          ),
        ),
      );
}

class _Legende extends StatelessWidget {
  const _Legende(this.texte, {this.dernier = false});

  final String texte;
  final bool dernier;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          _Fois(2, dernier: dernier),
          Flexible(
            child: Text(
              texte,
              style: NuitTexte.petit.enGris.copyWith(height: 20 / 15),
            ),
          ),
        ],
      );
}

/// Des cases de même largeur, sur autant de colonnes qu'il en tient.
class GrilleNuit extends StatelessWidget {
  const GrilleNuit({
    required this.cases,
    required this.min,
    this.colonnes,
    this.ecart = 0,
    this.interligne = 4,
    super.key,
  });

  /// Entre deux colonnes.
  final double ecart;

  /// Entre deux rangées.
  final double interligne;

  final List<Widget> cases;
  final double min;
  final int? colonnes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final besoin =
              min + (MediaQuery.textScalerOf(context).scale(15) - 15) * 3;
          final n = math.max(
            1,
            math.min(colonnes ?? 99, (c.maxWidth / besoin).floor()),
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: interligne,
            children: [
              for (var i = 0; i < cases.length; i += n)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: ecart,
                  children: [
                    for (var k = i; k < i + n; k++)
                      Expanded(
                        key: k < cases.length ? cases[k].key : null,
                        child: k < cases.length
                            ? cases[k]
                            : const SizedBox.shrink(),
                      ),
                  ],
                ),
            ],
          );
        },
      );
}

/// Un remplaçant : sa photo, son prénom, et combien de fois il a déjà
/// commencé sur le banc.
class JoueurBancNuit extends StatelessWidget {
  const JoueurBancNuit({
    required this.entree,
    this.fois = 0,
    this.dernier = false,
    this.choisi = false,
    this.grand = false,
    this.onTap,
    super.key,
  });

  final MatchCompositionEntry entree;
  final int fois;
  final bool dernier;
  final bool choisi;

  /// Sous le terrain : le prénom à la taille du texte. Sinon, dans le choix
  /// du bas, où tout est plus serré.
  final bool grand;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final nom = entree.displayName.trim();
    final contenu = AnimatedContainer(
      duration: NuitMouvement.dureeDe(
        context,
        const Duration(milliseconds: 150),
      ),
      constraints: BoxConstraints(minHeight: grand ? 0 : 76),
      padding: grand
          ? const EdgeInsets.fromLTRB(2, 8, 2, 5)
          : const EdgeInsets.symmetric(horizontal: 1, vertical: 4),
      decoration: BoxDecoration(
        color: choisi ? NuitCouleurs.rouge : NuitCouleurs.rouge.withAlpha(0),
        borderRadius: BorderRadius.circular(grand ? 18 : 16),
      ),
      child: Column(
        spacing: grand ? 4 : 3,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              PhotoNuit(
                entree: entree,
                taille: 44,
                gardien: entree.isGoalkeeper,
                tour: choisi,
              ),
              if (fois > 0)
                Positioned(
                  top: grand ? -6 : -3,
                  left: grand ? 36 : 33,
                  child: _Fois(fois, dernier: dernier),
                ),
            ],
          ),
          Text(
            nom,
            textAlign: TextAlign.center,
            style: grand
                ? NuitTexte.texte.copyWith(height: 20 / 18)
                : NuitTexte.petit.copyWith(height: 17 / 15),
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      selected: choisi,
      label: [nom, if (fois > 0) _ditFois(fois, dernier)].join(', '),
      child: onTap == null
          ? ExcludeSemantics(child: contenu)
          : NuitAppui(
              onTap: onTap,
              child: ExcludeSemantics(child: contenu),
            ),
    );
  }
}

/// Une ligne : la photo, puis le prénom.
class LigneJoueurNuit extends StatelessWidget {
  const LigneJoueurNuit({
    required this.entree,
    required this.lieu,
    required this.choix,
    required this.choisi,
    required this.onTap,
    super.key,
  });

  final MatchCompositionEntry entree;
  final String lieu;
  final ChoixNuit choix;
  final bool choisi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nom = entree.displayName.trim();
    return _CaseVolante(
      choix: choix,
      entree: entree,
      lieu: lieu,
      taille: 38,
      rang: true,
      child: _Deplacable(
        entree: entree,
        choix: null,
        taille: 38,
        child: Semantics(
          container: true,
          button: true,
          selected: choisi,
          label: nom,
          child: NuitAppui(
            onTap: onTap,
            rayon: 14,
            child: ExcludeSemantics(
              child: AnimatedContainer(
                duration: NuitMouvement.dureeDe(
                  context,
                  const Duration(milliseconds: 150),
                ),
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: choisi
                      ? NuitCouleurs.rouge
                      : NuitCouleurs.rouge.withAlpha(0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  spacing: 10,
                  children: [
                    PhotoNuit(
                      entree: entree,
                      taille: 38,
                      gardien: entree.isGoalkeeper,
                      tour: choisi,
                    ),
                    Expanded(
                      child: Text(
                        nom,
                        style: NuitTexte.texte.copyWith(height: 19 / 18),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Fois extends StatelessWidget {
  const _Fois(this.nombre, {this.dernier = false});

  final int nombre;
  final bool dernier;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minWidth: 21, minHeight: 21),
        padding: const EdgeInsets.symmetric(horizontal: 5),
        decoration: BoxDecoration(
          color: dernier ? NuitCouleurs.ambre : const Color(0xFF4A586D),
          borderRadius: BorderRadius.circular(11),
          boxShadow: [
            BoxShadow(color: NuitTeinte.ardoise.fond, spreadRadius: 2),
          ],
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            '$nombre',
            style: NuitTexte.petit.enFort.enChiffres.copyWith(
              height: 1,
              color: dernier ? NuitCouleurs.sol : Colors.white,
            ),
          ),
        ),
      );
}
