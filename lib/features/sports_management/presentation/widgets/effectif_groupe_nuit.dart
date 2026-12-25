import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_kit_scope.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';

/// L'effectif d'un match dans le nouveau design : une bulle par groupe, les
/// prénoms sur trois colonnes. Les admins et les joueurs voient la même ;
/// seuls les gestes changent.

/// Une bulle : « Convoqués 13 », puis ses joueurs.
class GroupeNuit extends StatelessWidget {
  const GroupeNuit({
    required this.titre,
    required this.nombre,
    required this.teinte,
    required this.joueurs,
    this.colonnes = 3,
    this.ici = false,
    super.key,
  });

  final String titre;
  final int nombre;
  final NuitTeinte teinte;
  final List<JoueurNuit> joueurs;
  final int colonnes;

  /// Le joueur choisi peut venir ici : un tour blanc.
  final bool ici;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
          NuitMesures.espace,
          0,
          NuitMesures.espace,
          NuitMesures.espace,
        ),
        child: AnimatedContainer(
          duration: NuitMouvement.dureeDe(
            context,
            const Duration(milliseconds: 200),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
            boxShadow: [
              BoxShadow(
                color: Colors.white.withValues(alpha: ici ? 1 : 0),
                spreadRadius: ici ? 3 : 0,
              ),
            ],
          ),
          child: Material(
            color: teinte.fond,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: teinte.bandeau,
                  constraints: const BoxConstraints(minHeight: 38),
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(
                    horizontal: NuitMesures.marge,
                  ),
                  child: Semantics(
                    header: true,
                    child:
                        Text('$titre  $nombre', style: NuitTexte.texte.enDemi),
                  ),
                ),
                if (joueurs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                    child: Text('Aucun joueur.', style: NuitTexte.texte.enGris),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 5, 6, 6),
                    child: LayoutBuilder(builder: _grille),
                  ),
              ],
            ),
          ),
        ),
      );

  /// Un prénom plus long que sa case en prend deux : rien n'est coupé, rien
  /// ne rétrécit.
  Widget _grille(BuildContext context, BoxConstraints c) {
    // Texte agrandi : moins de colonnes, pour qu'elles restent alignées.
    final prenom = MediaQuery.textScalerOf(context).scale(48);
    final cloche = joueurs.any((j) => j.surRelance != null) ? 46 : 0;
    final colonnes =
        (c.maxWidth / (54 + prenom + cloche)).floor().clamp(1, this.colonnes);
    final large = c.maxWidth / colonnes;
    final lignes = <List<(JoueurNuit, int)>>[];
    var libre = 0;
    for (final j in joueurs) {
      final besoin = (j._besoin(context) / large).ceil().clamp(1, colonnes);
      if (besoin > libre) {
        lignes.add([]);
        libre = colonnes;
      }
      lignes.last.add((j, besoin));
      libre -= besoin;
    }
    return Column(
      children: [
        for (final ligne in lignes)
          Row(
            children: [
              for (final (j, n) in ligne) SizedBox(width: large * n, child: j),
            ],
          ),
      ],
    );
  }
}

/// Un joueur : sa photo, son prénom, « Coach » sous celui du coach.
class JoueurNuit extends StatelessWidget {
  const JoueurNuit({
    required this.id,
    required this.nom,
    required this.photoUrl,
    this.nomDeFamille,
    this.gardien = false,
    this.coach = false,
    this.choisi = false,
    this.onTap,
    this.retire = false,
    this.surRelance,
    this.relances = 0,
    this.enveloppe,
    super.key,
  });

  final String id;
  final String nom;
  final String? nomDeFamille;
  final String? photoUrl;
  final bool gardien;
  final bool coach;
  final bool choisi;
  final VoidCallback? onTap;

  /// Le toucher retire cet invité : une croix à droite.
  final bool retire;
  final VoidCallback? surRelance;

  /// Combien de fois il a déjà été relancé pour ce match.
  final int relances;

  /// Ce qui rend la case déplaçable (chez un admin).
  final Widget Function(Widget child)? enveloppe;

  static const _marge = 7.0;
  static const _photo = 32.0;

  /// La largeur qu'il faut pour que le morceau le plus long tienne.
  double _besoin(BuildContext context) {
    final echelle = MediaQuery.textScalerOf(context);
    double largeur(String t, TextStyle s) {
      final p = TextPainter(
        text: TextSpan(text: t, style: s),
        textDirection: TextDirection.ltr,
        textScaler: echelle,
      )..layout();
      final w = p.width;
      p.dispose();
      return w;
    }

    var mot = coach ? largeur('Coach', NuitTexte.petit) : 0.0;
    for (final m in RegExp(r'[^\s-]+-?').allMatches(nom)) {
      mot = math.max(mot, largeur(m[0]!, NuitTexte.texte));
    }
    var reste = _marge + _photo + _marge + 1;
    if (retire) reste += 23;
    if (surRelance != null) reste += 46;
    if (relances > 0) reste += 5 + largeur('$relances', NuitTexte.petit);
    return reste + mot;
  }

  @override
  Widget build(BuildContext context) {
    final nomEtPhoto = Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: const EdgeInsets.only(left: _marge),
      decoration: BoxDecoration(
        color: choisi ? NuitCouleurs.rouge : null,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
      ),
      child: Row(
        children: [
          PlayerAvatar(
            photoUrl: photoUrl,
            name: nom,
            lastName: nomDeFamille,
            isGoalkeeper: gardien,
            size: _photo,
            fallbackScale: 1,
          ),
          const SizedBox(width: _marge),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nom, style: NuitTexte.texte.copyWith(height: 19 / 18)),
                if (coach)
                  Text(
                    'Coach',
                    style: NuitTexte.petit.copyWith(
                      color: const Color(0xFFFFD27A),
                      height: 16 / 15,
                    ),
                  ),
              ],
            ),
          ),
          if (retire)
            const Padding(
              padding: EdgeInsets.only(right: 5),
              child: Icon(NuitIcones.close, size: 18, color: NuitCouleurs.gris),
            ),
        ],
      ),
    );
    Widget case_ = onTap == null
        ? nomEtPhoto
        : Semantics(
            container: true,
            button: true,
            selected: choisi,
            label: retire ? 'Retirer $nom' : null,
            hint: retire ? null : 'Touche pour sélectionner le joueur',
            child: NuitAppui(onTap: onTap, child: nomEtPhoto),
          );
    case_ = enveloppe?.call(case_) ?? case_;
    if (surRelance != null) {
      case_ = Row(
        children: [
          Expanded(child: case_),
          if (relances > 0)
            Padding(
              padding: const EdgeInsets.only(left: 5),
              child: ExcludeSemantics(
                child: Text('$relances', style: NuitTexte.petit.enGris),
              ),
            ),
          _Cloche(
            nom: relances > 0
                ? 'Relancer $nom (déjà $relances fois)'
                : 'Relancer $nom',
            relances: relances,
            onTap: surRelance!,
          ),
          const SizedBox(width: 2),
        ],
      );
    }
    return _CaseVolante(id: id, joueur: this, child: case_);
  }
}

/// La cloche : un rond noir. Elle sonne quand la relance est partie.
class _Cloche extends StatefulWidget {
  const _Cloche({
    required this.nom,
    required this.relances,
    required this.onTap,
  });

  final String nom;
  final int relances;
  final VoidCallback onTap;

  @override
  State<_Cloche> createState() => _ClocheState();
}

class _ClocheState extends State<_Cloche> with SingleTickerProviderStateMixin {
  late final _sonne = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  static final _angles = TweenSequence<double>([
    for (final (a, b) in [(0, 24), (24, -20), (-20, 15), (15, -10), (-10, 5)])
      TweenSequenceItem(
        tween: Tween(begin: a * math.pi / 180, end: b * math.pi / 180)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 1,
      ),
    TweenSequenceItem(
      tween: Tween(begin: 5 * math.pi / 180, end: 0),
      weight: 1,
    ),
  ]);

  @override
  void didUpdateWidget(covariant _Cloche old) {
    super.didUpdateWidget(old);
    if (widget.relances > old.relances && !NuitMouvement.calme(context)) {
      _sonne.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _sonne.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        label: widget.nom,
        child: NuitAppui(
          echelle: .86,
          onTap: widget.onTap,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: Container(
                width: 34,
                height: 34,
                decoration: const BoxDecoration(
                  color: NuitCouleurs.sol,
                  shape: BoxShape.circle,
                ),
                child: AnimatedBuilder(
                  animation: _sonne,
                  builder: (context, child) => Transform.rotate(
                    angle: _angles.transform(_sonne.value),
                    alignment: const Alignment(0, -.84),
                    child: child,
                  ),
                  child: const Icon(
                    NuitIcones.cloche,
                    size: 20,
                    color: NuitCouleurs.encre,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Un joueur qui change de groupe vole jusqu'à sa nouvelle place.
/// [groupes] : le groupe de chaque joueur.
class VolsNuit extends StatefulWidget {
  const VolsNuit({required this.groupes, required this.child, super.key});

  final Map<String, String> groupes;
  final Widget child;

  @override
  State<VolsNuit> createState() => _VolsNuitState();
}

class _VolsNuitState extends State<VolsNuit> with TickerProviderStateMixin {
  final _cases = <String, _CaseVolanteState>{};
  final _enVol = <String, (OverlayEntry, AnimationController)>{};

  static const _courbe = Cubic(.45, .05, .15, 1);

  @override
  void didUpdateWidget(covariant VolsNuit old) {
    super.didUpdateWidget(old);
    if (NuitMouvement.calme(context)) return;
    // La mise en page d'avant est encore là : on note d'où chacun part.
    final departs = {
      for (final MapEntry(:key, :value) in widget.groupes.entries)
        if (old.groupes[key] != null && old.groupes[key] != value)
          if (_cases[key]?.place case final p?) key: p,
    };
    if (departs.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ecran = Offset.zero & MediaQuery.sizeOf(context);
      departs.forEach((id, depart) {
        final c = _cases[id];
        final arrivee = c?.place;
        if (c == null || arrivee == null) return;
        // Un prénom qui part ou arrive hors de l'écran ne vole pas.
        if (!ecran.overlaps(depart) || !ecran.overlaps(arrivee)) return;
        _vole(id, c.widget.joueur, depart, arrivee);
      });
    });
  }

  void _vole(String id, JoueurNuit joueur, Rect depart, Rect arrivee) {
    _pose(id);
    final va = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    // Le vol est dessiné hors de la page : il emporte la tenue du match.
    final kit =
        context.getInheritedWidgetOfExactType<CompositionKitScope>()?.kit;
    Widget etiquette = JoueurNuit(
      id: '',
      nom: joueur.nom,
      photoUrl: joueur.photoUrl,
      nomDeFamille: joueur.nomDeFamille,
      gardien: joueur.gardien,
      coach: joueur.coach,
    );
    if (kit != null) {
      etiquette = CompositionKitScope(kit: kit, child: etiquette);
    }
    final entree = OverlayEntry(
      builder: (context) => AnimatedBuilder(
        animation: va,
        child: etiquette,
        builder: (context, child) {
          final t = _courbe.transform(va.value);
          final o = Offset.lerp(depart.topLeft, arrivee.topLeft, t)!;
          final plein = va.value < .14
              ? va.value / .14
              : va.value < .7
                  ? 1.0
                  : (1 - va.value) / .3;
          return Positioned(
            left: o.dx,
            top: o.dy,
            width: depart.width,
            child: IgnorePointer(
              child: Transform.scale(
                scale: 1 + .09 * math.sin(math.pi * t),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: NuitCouleurs.sol.withValues(alpha: plein),
                    borderRadius:
                        BorderRadius.circular(NuitMesures.rayonBouton),
                  ),
                  child: child,
                ),
              ),
            ),
          );
        },
      ),
    );
    _enVol[id] = (entree, va);
    _cases[id]?.cache(true);
    Overlay.of(context).insert(entree);
    va.forward().whenComplete(() {
      if (mounted) _pose(id);
    });
  }

  void _pose(String id) {
    final vol = _enVol.remove(id);
    if (vol == null) return;
    vol.$1.remove();
    vol.$1.dispose();
    vol.$2.dispose();
    _cases[id]?.cache(false);
  }

  @override
  void dispose() {
    for (final (entree, va) in _enVol.values) {
      entree.remove();
      entree.dispose();
      va.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _CaseVolante extends StatefulWidget {
  const _CaseVolante({
    required this.id,
    required this.joueur,
    required this.child,
  });

  final String id;
  final JoueurNuit joueur;
  final Widget child;

  @override
  State<_CaseVolante> createState() => _CaseVolanteState();
}

class _CaseVolanteState extends State<_CaseVolante> {
  _VolsNuitState? _vols;
  bool _cache = false;

  Rect? get place {
    final b = mounted ? context.findRenderObject() : null;
    return b is RenderBox && b.hasSize
        ? b.localToGlobal(Offset.zero) & b.size
        : null;
  }

  void cache(bool v) {
    if (mounted && v != _cache) setState(() => _cache = v);
  }

  void _inscris() => _vols?._cases[widget.id] = this;

  void _quitte(String id) {
    if (identical(_vols?._cases[id], this)) _vols!._cases.remove(id);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _vols = context.findAncestorStateOfType<_VolsNuitState>();
    _inscris();
  }

  @override
  void didUpdateWidget(covariant _CaseVolante old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id) _quitte(old.id);
    _inscris();
  }

  @override
  void dispose() {
    _quitte(widget.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Opacity(opacity: _cache ? 0 : 1, child: widget.child);
}

/// Un avertissement dans le panneau de l'effectif : une icône et sa phrase.
class AvertiNuit extends StatelessWidget {
  const AvertiNuit(
    this.texte, {
    this.icone = NuitIcones.alerte,
    this.couleur = NuitCouleurs.ambre,
    this.marge = const EdgeInsets.fromLTRB(4, 10, 4, 0),
    super.key,
  });

  final String texte;
  final IconData icone;
  final Color couleur;
  final EdgeInsets marge;

  @override
  Widget build(BuildContext context) => Padding(
        padding: marge,
        child: Row(
          spacing: 8,
          children: [
            Icon(icone, size: 21, color: couleur),
            Expanded(child: Text(texte, style: NuitTexte.texte)),
          ],
        ),
      );
}
