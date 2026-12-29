import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/storage/profile_photo_urls.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/features/matches/presentation/widgets/fiche_match_nuit.dart';
import 'package:petit_filet/features/sports_management/domain/match_composition.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_presentation.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/stade_nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/terrain_nuit.dart';

part 'film_nuit_plan.dart';
part 'film_nuit_scene.dart';
part 'film_nuit_ambiance.dart';

/// La vidéo de la compo. La fenêtre du match grandit
/// et devient l'affiche ; l'affiche se range en haut ; les joueurs arrivent
/// ligne par ligne dans la bulle du bas et rejoignent le terrain ; le terrain
/// se pose sur celui de la page.
///
/// Aucun film à télécharger : tout se calcule à partir d'une seule horloge.
Future<void> montreFilmNuit(
  BuildContext context, {
  required CompositionPresentationData data,
  CompositionLanding? landing,
}) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        transitionDuration: Duration.zero,
        reverseTransitionDuration: const Duration(milliseconds: 180),
        pageBuilder: (context, _, __) => FilmNuit(data: data, landing: landing),
        transitionsBuilder: (context, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );

class FilmNuit extends StatefulWidget {
  const FilmNuit({required this.data, this.landing, this.arret, super.key});

  final CompositionPresentationData data;

  /// Le terrain de la page, où la vidéo se pose.
  final CompositionLanding? landing;

  /// Pour les images : arrêtée à cet instant.
  @visibleForTesting
  final double? arret;

  @override
  State<FilmNuit> createState() => FilmNuitState();
}

class FilmNuitState extends State<FilmNuit>
    with SingleTickerProviderStateMixin {
  final _t = ValueNotifier<double>(0);
  late final Ticker _horloge = createTicker(_tic);
  Duration? _dernier;
  _Plan? _plan;
  ui.Image? _herbe;
  bool _cadree = false;
  bool _finie = false;
  bool _charge = false;

  /// Le grand stade. S'il est refusé, le terrain seul prend sa place.
  StadeNuit? _stade;
  bool _stadePret = false;
  bool _stadeTente = false;
  Uint8List? _ecusson;
  final _images = <int>[];
  int _allege = 0;
  Size? _tailleStade;

  /// Les moments utiles, une fois la vidéo prête.
  @visibleForTesting
  Map<String, double> get moments => _plan!.moments;

  /// Arrête la vidéo à un instant donné.
  @visibleForTesting
  void arrete(double t) {
    _horloge.stop();
    _avance(t);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _finie) return;
      TerrainNuit.enFilm.value = true;
      if (widget.arret case final t?) {
        _avance(t);
      } else {
        _horloge.start();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_charge) return;
    _charge = true;
    unawaited(_chargeHerbe());
    unawaited(_chargePhotos());
    if (!NuitMouvement.calme(context)) {
      unawaited(
        StadeNuit.charge().then((ok) => _stadePret = ok && mounted),
      );
      _chargeEcusson();
    }
  }

  /// La grande toile du tifo montre l'écusson du club.
  void _chargeEcusson() {
    final flux =
        ClubIdentity.crestImage.resolve(createLocalImageConfiguration(context));
    late final ImageStreamListener oreille;
    oreille = ImageStreamListener(
      (info, _) async {
        flux.removeListener(oreille);
        const l = StadeReglages.ecussonLarge, h = StadeReglages.ecussonHaut;
        try {
          final rec = ui.PictureRecorder();
          paintImage(
            canvas: Canvas(rec),
            rect: Rect.fromLTWH(0, 0, l.toDouble(), h.toDouble()),
            image: info.image,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          );
          final dessin = rec.endRecording();
          final image = await dessin.toImage(l, h);
          dessin.dispose();
          const brut = ui.ImageByteFormat.rawStraightRgba;
          final octets = await image.toByteData(format: brut);
          image.dispose();
          _ecusson = octets?.buffer.asUint8List();
        } catch (_) {
          // Sans écusson lisible, la toile reste vide.
        }
        info.dispose();
      },
      onError: (_, __) => flux.removeListener(oreille),
    );
    flux.addListener(oreille);
  }

  /// Le stade se prépare pendant que l'affiche est immobile : rien ne saccade.
  void _prepareStade(_Plan plan) {
    _stadeTente = true;
    if (!_stadePret) return;
    final kit = widget.data.kit;
    final une = kit?.body ?? NuitCouleurs.rouge;
    _stade = StadeNuit.cree(
      StadeReglages(
        taille: plan.taille,
        une: une,
        deux: kit?.trim ?? Colors.white,
        tuile: 96 / plan._sP,
        ecusson: _ecusson ??
            Uint8List(
              StadeReglages.ecussonLarge * StadeReglages.ecussonHaut * 4,
            ),
      ),
    );
  }

  /// Dans le noir, avant les projecteurs, on mesure : si le téléphone passe
  /// sous 38 images par seconde, le stade s'allège.
  void _juge(_Plan plan, int us) {
    final t = _t.value;
    if (_stade == null || _allege > 1) return;
    if (t < plan.tA + .1 || t > plan.rang1) return;
    _images.add(us);
    if (_images.length < 12) return;
    _images.sort();
    final milieu = _images[6];
    _images.clear();
    if (milieu > 26000) {
      _stade!.allege();
      _allege++;
    } else if (t > plan.tA + 1.95) {
      _allege = 9;
    }
  }

  Future<void> _chargeHerbe() async {
    try {
      final octets =
          await rootBundle.load('assets/composition/herbe_nuit.webp');
      final codec = await ui.instantiateImageCodec(octets.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      codec.dispose();
      if (mounted) {
        _herbe = image;
      } else {
        image.dispose();
      }
    } catch (_) {
      // Sans le grain d'herbe, le terrain reste un terrain.
    }
  }

  /// L'affiche laisse le temps aux photos d'arriver.
  Future<void> _chargePhotos() async {
    final slot = widget.data.kit?.slot;
    final urls = {
      for (final e in [...widget.data.field, ...widget.data.bench])
        KitPhotos.resolve(e.photoUrl, slot: slot)?.trim(),
      KitPhotos.resolve(widget.data.coach?.photoUrl, slot: slot)?.trim(),
    };
    for (final url in urls) {
      if (url == null || url.isEmpty) continue;
      unawaited(() async {
        try {
          final signee = await ProfilePhotoUrlCache.instance.resolve(url);
          if (signee == null || !mounted) return;
          await precacheImage(
            NetworkImage(
              signee,
              webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
            ),
            context,
            onError: (_, __) {},
          );
        } catch (_) {
          // Une photo qui manque laisse sa silhouette.
        }
      }());
    }
  }

  @override
  void dispose() {
    _horloge.dispose();
    _t.dispose();
    _herbe?.dispose();
    _stade?.fin();
    // Fermée par le bouton retour : la page retrouve son terrain.
    if (!_finie) scheduleMicrotask(() => TerrainNuit.enFilm.value = false);
    super.dispose();
  }

  void _tic(Duration quand) {
    final dt = _dernier == null
        ? 0.0
        : math.min(.05, (quand - _dernier!).inMicroseconds / 1e6);
    if (_dernier != null && _plan != null) {
      _juge(_plan!, (quand - _dernier!).inMicroseconds);
    }
    _dernier = quand;
    _avance(_t.value + dt);
  }

  void _avance(double t) {
    final plan = _plan;
    if (plan == null) return;
    if (!_cadree && t >= .5) _cadre();
    // L'écran a tourné : le stade n'est plus à la bonne taille.
    if (_stade != null && _tailleStade != plan.taille) {
      _stade!.fin();
      _stade = null;
    }
    // L'affiche attend le stade, mais pas après elle.
    if (!_stadeTente &&
        !plan.calme &&
        t >= 1.8 &&
        (_stadePret && _ecusson != null || t >= plan.tA - .15)) {
      _tailleStade = plan.taille;
      _prepareStade(plan);
    }
    if (t >= plan.duree) return _fini();
    _t.value = t;
  }

  /// Sous l'affiche, la page amène son terrain à l'écran.
  void _cadre() {
    _cadree = true;
    final c = widget.landing?.pitch.currentContext;
    if (c != null) ChoixNuit.cadreSansAttendre(c);
  }

  /// La page reprend la main : son terrain est là où la vidéo s'est posée.
  void _fini() {
    if (_finie) return;
    _finie = true;
    _horloge.stop();
    TerrainNuit.enFilm.value = false;
    if (mounted) unawaited(Navigator.of(context).maybePop());
  }

  void _passe() {
    _cadre();
    _fini();
  }

  Rect? _rectDe(BuildContext? c) {
    final b = c?.findRenderObject();
    final ici = context.findRenderObject();
    if (b is! RenderBox || !b.attached || !b.hasSize) return null;
    if (ici is! RenderBox || !ici.hasSize) return null;
    return ici.globalToLocal(b.localToGlobal(Offset.zero)) & b.size;
  }

  /// Le terrain de la page, là où il est maintenant.
  Rect? get _page => _rectDe(widget.landing?.pitch.currentContext);

  /// La page défile entre deux bords : en dessous, il y a ses boutons.
  Rect? get _vue {
    final c = widget.landing?.pitch.currentContext;
    return c == null ? null : _rectDe(Scrollable.maybeOf(c)?.context);
  }

  @override
  Widget build(BuildContext context) {
    Widget film = Material(
      type: MaterialType.transparency,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: 'La composition en vidéo',
        child: LayoutBuilder(
          builder: (context, c) {
            final echelle = MediaQuery.textScalerOf(context);
            var plan = _plan;
            if (plan == null ||
                plan.taille != c.biggest ||
                plan.echelle != echelle) {
              final pitch = widget.landing?.pitch.currentContext;
              plan = _plan = _Plan(
                data: widget.data,
                taille: c.biggest,
                echelle: echelle,
                haut: MediaQuery.paddingOf(context).top,
                bas: MediaQuery.paddingOf(context).bottom,
                calme: NuitMouvement.calme(context),
                page: pitch == null ? null : _rectGlobal(pitch),
                fenetre: pitch == null ? null : FicheNuit.fenetreDe(pitch),
              );
            }
            final pret = plan;
            return ValueListenableBuilder(
              valueListenable: _t,
              builder: (context, t, _) => _Image(
                plan: pret,
                t: t,
                page: t >= pret.fin ? _page : null,
                vue: t >= pret.fin ? _vue : null,
                herbe: _herbe,
                stade: _stade,
                surPasse: _passe,
              ),
            );
          },
        ),
      ),
    );
    final kit = widget.data.kit;
    if (kit != null) film = CompositionKitScope(kit: kit, child: film);
    return BlockSemantics(child: film);
  }

  /// La vidéo couvre tout l'écran : le repère de l'écran est le sien.
  static Rect? _rectGlobal(BuildContext c) {
    final b = c.findRenderObject();
    return b is RenderBox && b.attached && b.hasSize
        ? b.localToGlobal(Offset.zero) & b.size
        : null;
  }
}

/// L'image à l'instant [t].
class _Image extends StatelessWidget {
  const _Image({
    required this.plan,
    required this.t,
    required this.page,
    required this.vue,
    required this.herbe,
    required this.stade,
    required this.surPasse,
  });

  final _Plan plan;
  final double t;
  final Rect? page;
  final Rect? vue;
  final ui.Image? herbe;
  final StadeNuit? stade;
  final VoidCallback surPasse;

  static const _foot = Color(0xFF091640);
  static const _clair = Color(0xFFDBE4F5);

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final calme = p.calme;
    final w = p.w, h = p.h;
    // À la fin, tout glisse jusqu'à la page.
    final s = calme ? 0.0 : _doux(_seg(t, p.fin, p.fin + .85));
    final base = s > 0 ? _Base.entre(p.enHaut, p.baseDe(page), s) : p.enHaut;
    final cam = p.camera(t, base);
    final v = (math.sin(cam.th) / .72).clamp(0.0, 1.0);

    Widget film = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: Opacity(
              opacity: t >= p.fin
                  ? 1 - _seg(t, p.fin + .3, p.fin + .85)
                  : t < .5
                      ? (calme ? _seg(t, 0, .35) : 0)
                      : 1,
              child: const ColoredBox(color: NuitCouleurs.sol),
            ),
          ),
        ),
        // Préparé sous l'affiche, il est déjà en place quand elle se range.
        if (stade != null || t >= (calme ? .3 : p.tA - .02))
          Positioned.fill(child: _terrain(cam, base, v)),
        for (final j in p.surPelouse)
          ..._joueur(j, cam, base, v, devant: false),
        for (final j in p.surPelouse) ..._nomSurPelouse(j, cam, base, v),
        _bulle(),
        for (final j in p.joueurs) ..._joueur(j, cam, base, v, devant: true),
        _affiche(s),
        Positioned(
          right: p.gauche + 20,
          top: p.haut + 10 + (p.hb - 44) / 2,
          child: Opacity(
            opacity:
                t >= p.fin ? 1 - _seg(t, p.fin, p.fin + .2) : _seg(t, .35, .6),
            child: IgnorePointer(
              ignoring: t > p.fin,
              child: Semantics(
                button: true,
                label: 'Passer',
                child: NuitAppui(
                  onTap: surPasse,
                  child: ExcludeSemantics(
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: NuitCouleurs.sol,
                        borderRadius:
                            BorderRadius.circular(NuitMesures.rayonBouton),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text('Passer', style: NuitTexte.texte.enDemi),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    // Sur un petit téléphone, le bas du terrain passe sous les boutons de la
    // page.
    final bord = vue?.bottom ?? h;
    if (s > 0 && page != null && page!.bottom > bord) {
      final k = (h - bord) * _doux(_seg(t, p.fin + .4, p.fin + .85));
      film = ClipRect(
        clipper: _Forme(Rect.fromLTRB(0, 0, w, h - k), 0),
        child: film,
      );
    }
    if (calme && t > p.fin) {
      film = Opacity(opacity: 1 - _seg(t, p.fin, p.duree), child: film);
    }
    return Listener(behavior: HitTestBehavior.opaque, child: film);
  }

  /// Vu d'au-dessus, il reprend la forme de celui de la page.
  Widget _terrain(_Camera cam, _Base b, double v) {
    final p = plan;
    final c = p.calme ? 1.0 : _doux(_seg(t, p.tT - .62, p.tT - .06));
    final forme = Rect.lerp(Offset.zero & p.taille, p.terrainDe(b), c)!;
    final ronds = <(Offset, double, double)>[];
    final ombres = <(Offset, double, double)>[];
    for (final a in p.surPelouse) {
      final u = p.calme ? _seg(t, a.t1, a.t2) : _seg(t, a.t2 - .3, a.t2);
      if (u > 0 && v > 0) {
        ombres.add((
          Offset(a.x, a.y - .3),
          _mi(7.5, 4.6, u),
          .42 * u * math.min(1, v * 2),
        ));
      }
      final r = _seg(t, a.t2, a.t2 + .55);
      if (!p.calme && r > 0 && r < 1) {
        ronds.add((Offset(a.x, a.y), _mi(3, 9.5, _arrive(r)), .85 * (1 - r)));
      }
    }
    final grand = stade;
    if (grand != null && grand.vivant) {
      grand.dessine(
        (
          x: cam.x,
          y: cam.y,
          th: cam.th,
          p: cam.p,
          s: cam.s,
          cx: cam.cx,
          cy: cam.cy,
        ),
        p.ambiance(t, v, ronds, ombres),
      );
      return ClipRRect(
        clipper: _FormeRonde(forme, NuitMesures.rayonBulle * c),
        child: grand.vue,
      );
    }
    return ClipRRect(
      clipper: _FormeRonde(forme, NuitMesures.rayonBulle * c),
      child: CustomPaint(
        painter: _Scene(
          cam: cam,
          v: v,
          z: b.z,
          drapeau: p.data.kit?.body ?? NuitCouleurs.rouge,
          herbe: herbe,
          ronds: ronds,
          ombres: ombres,
        ),
      ),
    );
  }

  /// Un joueur : il arrive dans la bulle, puis rejoint sa place. Les
  /// remplaçants descendent s'asseoir : leur banc est sous le terrain.
  List<Widget> _joueur(
    _Joueur a,
    _Camera cam,
    _Base b,
    double v, {
    required bool devant,
  }) {
    final p = plan;
    final calme = p.calme;
    if (t < a.t0) return const [];
    final d = a.coach ? 0.0 : _seg(t, a.t1, a.t2);
    if (d >= 1 && !a.terrain) return const [];
    if ((d < 1) != devant) return const [];
    final u = _seg(t, a.t0, a.t0 + .5);
    final x0 = a.de.dx, y0 = a.de.dy;
    var x = x0;
    var y = y0 + (calme ? 0 : 26 * (1 - _arrive(u)));
    var k = a.t * (calme ? 1 : _mi(.62, 1, _elan(u)));
    var op = math.min(1.0, u * 3);
    var kx = 1.0, ky = 1.0;
    if (a.coach) {
      y += (p.hBulle + 20 + p.bas) * _doux(_seg(t, p.fin, p.fin + .5));
    } else if (d > 0) {
      double gx, gy, gk;
      if (a.terrain) {
        final q = cam.regard(a.x, a.y);
        gk = p.tailleDe(cam, q.k, v);
        gx = q.x;
        gy = q.y - gk / 2 * math.min(1, v * 1.25);
      } else {
        gx = x0;
        gy = p.h + a.t * .7;
        gk = a.t * .86;
      }
      if (calme) {
        if (d < .5) {
          op *= 1 - d * 2;
        } else {
          x = gx;
          y = gy;
          k = gk;
          op *= d * 2 - 1;
        }
      } else {
        final e = _doux(d);
        final saut = a.terrain
            ? -(46 + .14 * Offset(gx - x0, gy - y0).distance) * 4 * d * (1 - d)
            : -14 * math.sin(math.pi * math.min(1, d * 2.2));
        x = _mi(x0, gx, e);
        y = _mi(y0, gy, e) + saut;
        k = _mi(a.t, gk, e);
        // Il se pose : un petit rebond, tout de suite calmé.
        final r = (t - a.t2) / .42;
        if (r > 0 && r < 1) {
          final j = math.sin(math.pi * r * 2) * (1 - r) * .13;
          ky = 1 - j;
          kx = 1 + j * .7;
          y += gk / 2 * j;
        }
      }
    }
    if (op <= 0) return const [];
    const m = _Joueur.dessin;
    return [
      Positioned(
        left: x - m / 2,
        top: y - m / 2,
        width: m,
        height: m,
        child: IgnorePointer(
          child: Opacity(
            opacity: op.clamp(0, 1),
            child: Transform.scale(
              scaleX: k * kx / m,
              scaleY: k * ky / m,
              child: a.vue,
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> _nomSurPelouse(_Joueur a, _Camera cam, _Base b, double v) {
    final p = plan;
    if (t < a.t0) return const [];
    final o = p.calme
        ? _seg(t, a.t1 + .25, a.t2)
        : math.max(
            _seg(t, a.t2 - .08, a.t2 + .2) *
                (a.derniere ? 1 : 1 - _seg(t, a.fin + .75, a.fin + 1.1)),
            _seg(t, p.tT - .55, p.tT - .2),
          );
    if (o <= 0) return const [];
    final q = cam.regard(a.x, a.y);
    final z = _mi(b.z, 1, v);
    final large = a.nom.width;
    final droit = q.x + _mi(a.nom.dx * b.z, 0, v);
    final x = v > 0 && large < p.w - 8
        ? _mi(
            droit,
            _dans(droit + a.cote * v, large / 2 + 4, p.w - large / 2 - 4),
            math.min(1, v * 3),
          )
        : droit;
    final y = q.y + _mi(a.nom.dy * b.z, _Plan.sousLesPieds + a.sous, v);
    return [
      Positioned(
        left: x - large / 2,
        top: y,
        width: large,
        height: a.nom.height,
        child: IgnorePointer(
          child: Opacity(
            opacity: o.clamp(0, 1),
            child: Transform.scale(
              scale: z,
              alignment: Alignment.topCenter,
              child: a.etiquette,
            ),
          ),
        ),
      ),
    ];
  }

  /// La bulle du bas : une ligne de joueurs à la fois.
  Widget _bulle() {
    final p = plan;
    final calme = p.calme;
    if (p.lignes.isEmpty) return const SizedBox.shrink();
    final debut = p.lignes.first.debut;
    final entre = calme ? 1.0 : _arrive(_seg(t, debut - .35, debut + .15));
    final sort = _doux(_seg(t, p.fin, p.fin + .5));
    if (entre <= 0) return const SizedBox.shrink();
    return Positioned(
      left: p.gauche + 10,
      width: p.large - 20,
      top: p.yBulle + (p.hBulle + 20 + p.bas) * (1 - entre + sort),
      height: p.hBulle,
      child: Opacity(
        opacity: calme ? _seg(t, p.tA, p.tA + .3) : 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
          child: ColoredBox(
            color: NuitTeinte.ardoise.fond,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: p.hTitre,
                  child: ColoredBox(color: NuitTeinte.ardoise.bandeau),
                ),
                for (final (i, e) in p.lignes.indexed) ..._ligne(i, e),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Iterable<Widget> _ligne(int i, _Ligne e) sync* {
    final p = plan;
    final calme = p.calme;
    final o = _seg(t, e.debut, e.debut + .25) *
        (i == p.lignes.length - 1 ? 1 : 1 - _seg(t, e.fin - .55, e.fin - .32));
    if (o <= 0) return;
    yield Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: p.hTitre,
      child: Opacity(
        opacity: o,
        child: Transform.translate(
          offset: Offset(
            calme ? 0 : 26 * (1 - _arrive(_seg(t, e.debut, e.debut + .4))),
            0,
          ),
          child: Center(
            child: Text(e.titre, style: NuitTexte.texte.enDemi),
          ),
        ),
      ),
    );
    for (final a in e.joueurs) {
      final op = math.min(
        _seg(t, a.t0 + .1, a.t0 + .4),
        a.coach ? 1.0 : 1 - _seg(t, a.t1, a.t1 + .18),
      );
      if (op <= 0) continue;
      yield Positioned.fromRect(
        rect: a.place,
        child: Opacity(
          opacity: op,
          child: Transform.translate(
            offset: Offset(
              0,
              calme ? 0 : 10 * (1 - _arrive(_seg(t, a.t0 + .1, a.t0 + .5))),
            ),
            child: Align(
              alignment: a.aCote ? Alignment.centerLeft : Alignment.topCenter,
              child: Text(
                a.prenom,
                textAlign: a.aCote ? TextAlign.left : TextAlign.center,
                style: _Plan.style,
              ),
            ),
          ),
        ),
      );
    }
  }

  /// L'affiche : la fenêtre du match grandit, reste, puis se range en haut.
  Widget _affiche(double s) {
    final p = plan;
    final calme = p.calme;
    final w = p.w, h = p.h;
    final ev = calme ? 1.0 : _doux(_seg(t, 0, .5));
    final ra = calme ? 0.0 : _doux(_seg(t, p.tA, p.tA + .72));
    final plein = Offset.zero & p.taille;
    final forme = ra <= 0
        ? Rect.lerp(p.fenetre, plein, ev)!
        : Rect.lerp(plein, p.bandeau, ra)!;
    final rayon = NuitMesures.rayonBulle * (ra <= 0 ? 1 - ev : ra);
    final fond = calme ? 1 - _seg(t, p.tA, p.tA + .4) : 1.0;
    final tete =
        calme ? 1.0 : math.max(1 - _seg(t, .3, .9), _seg(t, p.tA, p.tA + .35));
    final monte = -(p.yb + 10) * _doux(_seg(t, p.fin, p.fin + .5));
    // Rangée, il ne reste que le bandeau.
    final corps = t < p.tA + .8;
    return Positioned(
      left: 0,
      top: s > 0 ? monte : 0,
      width: w,
      height: h,
      child: IgnorePointer(
        child: Opacity(
          opacity: calme ? _seg(t, 0, .35) : _seg(t, 0, .16),
          child: Stack(
            children: [
              if (fond > 0)
                Positioned.fill(
                  child: Opacity(
                    opacity: fond,
                    child: ClipRRect(
                      clipper: _FormeRonde(forme, rayon),
                      child: ColoredBox(
                        color: NuitTeinte.marine.fond,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Opacity(
                              opacity: tete,
                              child: SizedBox(
                                height: p.yb + 10,
                                child: ColoredBox(
                                  color: NuitTeinte.marine.bandeau,
                                ),
                              ),
                            ),
                            if (corps) ...[
                              Expanded(child: _qui(ra)),
                              _quand(ra),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Positioned.fromRect(rect: p.bandeau, child: _range()),
            ],
          ),
        ),
      ),
    );
  }

  /// Le contenu de l'affiche s'efface quand elle se range.
  double get _reste =>
      plan.calme ? 1 : 1 - _seg(t, plan.tA + .08, plan.tA + .42);

  Widget _entre(double a, Widget child, {Offset de = Offset.zero, double? g}) {
    if (plan.calme) return child;
    final u = _seg(t, a, a + .6);
    final e = _arrive(u);
    return Opacity(
      opacity: math.min(1, u * 2.4),
      child: g == null
          ? Transform.translate(offset: de * (1 - e), child: child)
          : Transform.scale(scale: _mi(g, 1, _elan(u)), child: child),
    );
  }

  Widget _qui(double ra) {
    final p = plan;
    final grand = NuitTexte.grand.enDemi.copyWith(height: 30 / 24);
    double cq(double min, double part, double max) =>
        (p.h * part).clamp(min, max).toDouble();
    return Opacity(
      opacity: _reste,
      child: Transform.translate(
        offset: Offset(0, -90 * ra),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: math.min(p.w - 56, 480),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    _entre(
                      .3,
                      // Un seul mot : il se serre plutôt que de se couper.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Composition',
                          style:
                              NuitTexte.score.enDemi.copyWith(height: 48 / 44),
                        ),
                      ),
                      de: const Offset(0, 26),
                    ),
                    SizedBox(height: cq(12, .033, 26) - 4),
                    _entre(
                      .42,
                      Image(
                        image: ClubIdentity.crestImage,
                        width: cq(70, .166, 128),
                        height: cq(84, .2, 154),
                        filterQuality: FilterQuality.medium,
                      ),
                      g: .55,
                    ),
                    SizedBox(height: cq(10, .028, 22) - 4),
                    _entre(
                      .62,
                      Text(
                        p.data.homeName,
                        textAlign: TextAlign.center,
                        style: grand,
                      ),
                      de: const Offset(-40, 0),
                    ),
                    _entre(
                      .8,
                      Text(
                        'VS',
                        style: NuitTexte.texte.enDemi.copyWith(height: 34 / 18),
                      ),
                    ),
                    _entre(
                      .74,
                      Text(
                        p.data.awayName,
                        textAlign: TextAlign.center,
                        style: grand,
                      ),
                      de: const Offset(40, 0),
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

  Widget _quand(double ra) {
    final p = plan;
    final quand = p.data.kickoffAt?.toClub();
    final date = NuitTexte.grand.enFort.copyWith(height: 32 / 24);
    final lignes = [
      if (quand != null) ...[
        Text(
          '${_jours[quand.weekday - 1]} ${nuitJourEnMots(quand, annee: true)}',
          textAlign: TextAlign.center,
          style: date,
        ),
        Text(AppFormats.time(p.data.kickoffAt!), style: date),
      ],
      if (p.data.typeLabel != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            p.data.typeLabel!,
            textAlign: TextAlign.center,
            style: NuitTexte.texte.enDemi.copyWith(color: _clair),
          ),
        ),
      if (p.data.address?.trim().isNotEmpty ?? false)
        Text(
          p.data.address!.trim(),
          textAlign: TextAlign.center,
          style: NuitTexte.texte.enDemi,
        ),
    ];
    return ColoredBox(
      color: _foot,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          (p.h * .028).clamp(14, 22),
          24,
          (p.h * .044).clamp(18, 34) + p.bas,
        ),
        child: Opacity(
          opacity: _reste,
          child: Transform.translate(
            offset: Offset(0, -90 * ra),
            child: Column(
              children: [
                for (final (i, l) in lignes.indexed)
                  if (p.calme)
                    l
                  else
                    Opacity(
                      opacity: _arrive(_seg(t, .9 + i * .07, 1.45 + i * .07)),
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          22 *
                              (1 -
                                  _arrive(
                                    _seg(t, .9 + i * .07, 1.45 + i * .07),
                                  )),
                        ),
                        child: l,
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static const _jours = [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];

  /// L'affiche rangée : l'écusson, le club, le dispositif, et « Passer ».
  Widget _range() {
    final p = plan;
    final o =
        p.calme ? _seg(t, p.tA, p.tA + .4) : _seg(t, p.tA + .35, p.tA + .7);
    if (o <= 0) return const SizedBox.shrink();
    return Opacity(
      opacity: o,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: NuitTeinte.marine.bandeau,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12, 8, p.largePasse + 22, 8),
          child: Row(
            spacing: 10,
            children: [
              Image(image: ClubIdentity.crestImage, width: 34, height: 41),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.club,
                      style: _Plan.styleClub.copyWith(color: _clair),
                    ),
                    Text('Le onze de départ', style: _Plan.style),
                    if (p.codeDessous) Text(p.code!, style: _Plan.style),
                  ],
                ),
              ),
              if (p.code != null && !p.codeDessous)
                Text(p.code!, style: _Plan.style),
            ],
          ),
        ),
      ),
    );
  }
}

class _Forme extends CustomClipper<Rect> {
  const _Forme(this.rect, this.rayon);

  final Rect rect;
  final double rayon;

  @override
  Rect getClip(Size size) => rect;

  @override
  bool shouldReclip(_Forme old) => old.rect != rect;
}

class _FormeRonde extends CustomClipper<RRect> {
  const _FormeRonde(this.rect, this.rayon);

  final Rect rect;
  final double rayon;

  @override
  RRect getClip(Size size) =>
      RRect.fromRectAndRadius(rect, Radius.circular(rayon));

  @override
  bool shouldReclip(_FormeRonde old) => old.rect != rect || old.rayon != rayon;
}

double _seg(double t, double a, double b) =>
    ((t - a) / (b - a)).clamp(0.0, 1.0);
double _doux(double t) => t * t * (3 - 2 * t);
double _mi(double a, double b, double e) => a + (b - a) * e;
double _arrive(double t) => 1 - math.pow(1 - t, 3).toDouble();
double _elan(double t) {
  final u = t - 1;
  return 1 + 2.3 * u * u * u + 1.3 * u * u;
}

/// Comme `clamp`, quand les bornes peuvent se croiser.
double _dans(double x, double a, double b) =>
    b < a ? (a + b) / 2 : x.clamp(a, b).toDouble();
