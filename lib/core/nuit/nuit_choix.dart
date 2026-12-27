import 'dart:async';

import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nuit_boutons.dart';
import 'package:petit_filet/core/nuit/nuit_icones.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';

/// Une seule façon de montrer ce qui est choisi : le rouge plein.
/// [dedans] : le même choix, à l'intérieur d'une bulle.
class NuitOnglets<T> extends StatelessWidget {
  const NuitOnglets({
    required List<(T, String)> choix,
    required this.valeur,
    required this.onChange,
    this.dedans = false,
    this.hauteur = 50,
    this.nom,
    super.key,
  })  : textes = choix,
        contenus = null;

  /// Le même choix, avec un contenu fait ailleurs (un texte et son nombre…).
  const NuitOnglets.libre({
    required List<(T, Widget)> choix,
    required this.valeur,
    required this.onChange,
    this.dedans = false,
    this.hauteur = 50,
    this.nom,
    super.key,
  })  : contenus = choix,
        textes = null;

  final List<(T, String)>? textes;
  final List<(T, Widget)>? contenus;
  final T? valeur;
  final ValueChanged<T>? onChange;
  final bool dedans;

  /// Une seconde rangée, sous une première, est un peu plus basse.
  final double hauteur;
  final String? nom;

  @override
  Widget build(BuildContext context) {
    final choix = contenus ??
        [
          for (final (k, t) in textes!)
            (
              k,
              // Un mot seul rétrécit au lieu de se couper en deux.
              t.contains(' ')
                  ? Text(t, textAlign: TextAlign.center)
                  : FittedBox(fit: BoxFit.scaleDown, child: Text(t)),
            )
        ];
    final n = choix.length;
    final i = choix.indexWhere((c) => c.$1 == valeur);
    // Le tour de la pastille est plus fin dans une rangée plus basse.
    final tour = dedans || hauteur < 50 ? 4.0 : 5.0;
    final h = Container(
      padding: EdgeInsets.symmetric(horizontal: tour),
      decoration: BoxDecoration(
        color: dedans ? NuitCouleurs.sol : NuitTeinte.ardoise.fond,
        borderRadius: BorderRadius.circular(dedans ? 26 : 25),
      ),
      child: Stack(
        children: [
          if (i >= 0)
            Positioned.fill(
              child: AnimatedAlign(
                alignment: Alignment(n == 1 ? 0 : -1 + 2 * i / (n - 1), 0),
                duration: NuitMouvement.dureeDe(context),
                curve: NuitMouvement.ressort,
                child: FractionallySizedBox(
                  widthFactor: 1 / n,
                  heightFactor: 1,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: tour),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: NuitCouleurs.rouge,
                        borderRadius: BorderRadius.circular(22),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (k, t) in choix)
                  Expanded(
                    child: Semantics(
                      container: true,
                      button: true,
                      inMutuallyExclusiveGroup: true,
                      selected: k == valeur,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(25),
                        highlightColor: Colors.transparent,
                        onTap: onChange == null ? null : () => onChange!(k),
                        child: Container(
                          constraints: BoxConstraints(
                            minHeight: dedans ? 52 : hauteur,
                          ),
                          alignment: Alignment.center,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: DefaultTextStyle(
                            textAlign: TextAlign.center,
                            style: k == valeur
                                ? NuitTexte.texte.enDemi
                                    .copyWith(color: Colors.white)
                                : NuitTexte.texte.enGris,
                            child: t,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    final o = Semantics(container: true, label: nom, child: h);
    return dedans
        ? o
        : Padding(
            padding: const EdgeInsets.fromLTRB(
              NuitMesures.espace,
              0,
              NuitMesures.espace,
              NuitMesures.espace,
            ),
            child: o,
          );
  }
}

/// Un bouton noir qui passe au rouge quand il est choisi.
class NuitTuile extends StatelessWidget {
  const NuitTuile({
    required this.choisi,
    required this.onTap,
    this.texte,
    this.child,
    this.haut = 50,
    super.key,
  });

  final bool choisi;
  final VoidCallback? onTap;
  final String? texte;

  /// Sa hauteur, tant que son texte tient sur une ligne.
  final double haut;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final style = choisi
        ? NuitTexte.texte.copyWith(color: Colors.white)
        : NuitTexte.texte;
    return Semantics(
      container: true,
      button: true,
      selected: choisi,
      child: Opacity(
        opacity: onTap == null ? .42 : 1,
        child: NuitAppui(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: haut),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: choisi ? NuitCouleurs.rouge : NuitCouleurs.sol,
              borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
            ),
            child: child ?? _Nom(texte ?? '', style),
          ),
        ),
      ),
    );
  }
}

/// Un mot seul rétrécit au lieu de se couper en deux, sauf à son trait d'union.
class _Nom extends StatelessWidget {
  const _Nom(this.nom, this.style, {this.debut = false});

  final String nom;
  final TextStyle style;
  final bool debut;

  @override
  Widget build(BuildContext context) => nom.contains(RegExp('[ -]'))
      ? Text(
          nom,
          textAlign: debut ? TextAlign.start : TextAlign.center,
          style: style,
        )
      : FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(nom, style: style),
        );
}

/// Un choix d'une feuille longue : un joueur, un système, ou une réponse sur
/// toute la largeur avec son dessin et une précision dessous.
class NuitChoixLong extends StatelessWidget {
  const NuitChoixLong(
    this.nom, {
    required this.onTap,
    this.choisi = false,
    this.icone,
    this.dit,
    this.debut = false,
    super.key,
  });

  final String nom;
  final VoidCallback onTap;
  final bool choisi;
  final IconData? icone;
  final String? dit;

  /// Rangé au début de la ligne, pas au milieu.
  final bool debut;

  @override
  Widget build(BuildContext context) {
    final large = debut || dit != null;
    final texte = _Nom(
      nom,
      NuitTexte.texte.copyWith(height: 19 / 18),
      debut: large,
    );
    return Semantics(
      container: true,
      button: true,
      selected: choisi,
      child: NuitAppui(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 50),
          padding: large
              ? const EdgeInsets.symmetric(horizontal: 14, vertical: 8)
              : const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: choisi ? NuitCouleurs.rouge : NuitCouleurs.sol,
            borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
          ),
          child: Row(
            mainAxisAlignment:
                debut ? MainAxisAlignment.start : MainAxisAlignment.center,
            spacing: large ? 12 : 8,
            children: [
              if (icone != null) Icon(icone, size: 24),
              Flexible(
                child: dit == null
                    ? texte
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          texte,
                          Text(
                            dit!,
                            style: NuitTexte.petit.copyWith(
                              height: 18 / 15,
                              color: choisi
                                  ? const Color(0xFFFFE1E5)
                                  : NuitCouleurs.gris,
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ce qui est déjà choisi : sa liste s'ouvre dessus, au milieu si elle peut.
class NuitEnVue extends StatefulWidget {
  const NuitEnVue({required this.child, super.key});

  final Widget child;

  @override
  State<NuitEnVue> createState() => _NuitEnVueState();
}

class _NuitEnVueState extends State<NuitEnVue> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: .5);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Une case à cocher (ou ronde, s'il n'y a qu'une réponse) : toute la ligne se
/// touche.
class NuitCoche extends StatelessWidget {
  const NuitCoche({
    required this.texte,
    required this.valeur,
    required this.onChange,
    this.ronde = false,
    this.dit,
    this.marge = 0,
    this.avant,
    this.gauche = false,
    this.dedans,
    super.key,
  });

  final String texte;

  /// De chaque côté : `NuitMesures.marge` quand la ligne touche les bords de
  /// sa bulle, dans [NuitLignes].
  final double marge;

  /// Une photo, avant le texte.
  final Widget? avant;

  /// La case avant la phrase, au lieu d'après.
  final bool gauche;

  /// Au-dessus et au-dessous, quand la ligne est dans `NuitChoixFeuille`.
  final double? dedans;
  final String? dit;
  final bool valeur;
  final bool ronde;
  final ValueChanged<bool>? onChange;

  Widget _case(BuildContext context) => Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: valeur ? NuitCouleurs.rouge : null,
          border:
              valeur ? null : Border.all(color: NuitCouleurs.bord, width: 2),
          borderRadius: BorderRadius.circular(ronde ? 13 : 8),
        ),
        child: AnimatedScale(
          scale: valeur ? 1 : 0,
          duration: NuitMouvement.dureeDe(context),
          curve: NuitMouvement.ressort,
          child: const Icon(
            NuitIcones.check,
            size: 20,
            color: NuitCouleurs.encre,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          checked: valeur,
          inMutuallyExclusiveGroup: ronde,
          enabled: onChange != null,
          child: InkWell(
            onTap: onChange == null ? null : () => onChange!(!valeur),
            child: Opacity(
              opacity: onChange == null ? .42 : 1,
              child: ConstrainedBox(
                // Dans une liste, la ligne respire un peu plus.
                constraints: BoxConstraints(
                  minHeight: dedans != null
                      ? 0
                      : marge > 0
                          ? 58
                          : 50,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: dedans ?? (marge > 0 ? 7 : 6),
                    horizontal: marge,
                  ),
                  child: Row(
                    // Une phrase sous le nom : la case reste en face du nom.
                    crossAxisAlignment: dedans != null && gauche
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.center,
                    children: [
                      if (avant != null) ...[
                        avant!,
                        const SizedBox(width: 12),
                      ],
                      if (gauche) ...[
                        _case(context),
                        const SizedBox(width: 12)
                      ],
                      Expanded(
                        child: _Mots(texte, dit, ecart: dedans == null ? 0 : 2),
                      ),
                      if (!gauche) ...[
                        const SizedBox(width: 12),
                        _case(context)
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Un interrupteur : toute la ligne se touche.
class NuitInterrupteur extends StatelessWidget {
  const NuitInterrupteur({
    required this.texte,
    required this.valeur,
    required this.onChange,
    this.dit,
    this.marge = 0,
    this.serre = false,
    this.occupe = false,
    this.aide,
    super.key,
  });

  final String texte;

  /// De chaque côté : `NuitMesures.marge` quand la ligne touche les bords de
  /// sa bulle, dans [NuitLignes].
  final double marge;

  /// Seul sous autre chose, pas dans une liste de réglages : un peu plus bas.
  final bool serre;

  /// Le changement s'enregistre : on ne touche plus, sans que la ligne s'éteigne.
  final bool occupe;
  final String? dit;

  /// Une aide faite ailleurs, sous le texte.
  final Widget? aide;
  final bool valeur;
  final ValueChanged<bool>? onChange;

  @override
  Widget build(BuildContext context) {
    final haute = marge > 0 && !serre;
    final eteint = onChange == null;
    return MergeSemantics(
      child: Semantics(
        toggled: valeur,
        enabled: !eteint && !occupe,
        child: InkWell(
          onTap: eteint || occupe ? null : () => onChange!(!valeur),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: haute ? 58 : 50),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: haute ? 9 : 6,
                horizontal: marge,
              ),
              child: Row(
                children: [
                  Expanded(
                      child: _Mots(texte, dit, aide: aide, eteint: eteint)),
                  const SizedBox(width: 12),
                  Opacity(
                    opacity: occupe
                        ? .55
                        : eteint
                            ? .4
                            : 1,
                    child: _curseur(context),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _curseur(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 48,
        height: 28,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: valeur ? NuitCouleurs.rouge : NuitCouleurs.sol,
          borderRadius: BorderRadius.circular(14),
        ),
        child: AnimatedAlign(
          duration: NuitMouvement.dureeDe(context),
          curve: NuitMouvement.ressort,
          alignment: valeur ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: valeur ? Colors.white : NuitCouleurs.gris,
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
}

class _Mots extends StatelessWidget {
  const _Mots(
    this.texte,
    this.dit, {
    this.aide,
    this.eteint = false,
    this.ecart = 0,
  });

  final String texte;
  final String? dit;
  final Widget? aide;
  final bool eteint;
  final double ecart;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            texte,
            style: eteint ? NuitTexte.texte.enGris : NuitTexte.texte,
          ),
          if (dit != null) ...[
            SizedBox(height: ecart),
            Text(dit!, style: NuitTexte.petit.enGris),
          ],
          if (aide != null) aide!,
        ],
      );
}

/// Enregistre un réglage quand la personne a fini de le changer : un seul
/// envoi pour cinq appuis, et rien de perdu si elle quitte la page avant.
class NuitDiffere<T> {
  NuitDiffere(this._envoie);

  final Future<void> Function(T valeur) _envoie;
  static const _attente = Duration(milliseconds: 500);
  Timer? _minuterie;
  Future<void> _enCours = Future.value();
  T? _valeur;

  bool get enAttente => _minuterie != null;

  void change(T valeur) {
    _valeur = valeur;
    _minuterie?.cancel();
    _minuterie = Timer(_attente, vide);
  }

  Future<void> vide() async {
    if (_minuterie == null) return;
    _minuterie!.cancel();
    _minuterie = null;
    // L'un après l'autre : le dernier choix gagne toujours.
    final v = _valeur as T;
    await (_enCours = _enCours.then((_) => _envoie(v)));
  }
}

/// Un nombre avec moins et plus. [enregistre] n'est appelé qu'une fois la
/// personne arrêtée ; s'il échoue, le nombre revient à [valeur].
class NuitPas extends StatefulWidget {
  const NuitPas({
    required this.nom,
    required this.dit,
    required this.valeur,
    required this.enregistre,
    this.valeurs = const [],
    this.min = 0,
    this.max = 0,
    this.pas = 1,
    this.montre,
    super.key,
  });

  final String nom;
  final String Function(int v) dit;
  final int valeur;
  final Future<void> Function(int v) enregistre;

  /// Les seules valeurs possibles ; sinon de [min] à [max], de [pas] en [pas].
  final List<int> valeurs;
  final int min;
  final int max;
  final int pas;
  final String Function(int v)? montre;

  @override
  State<NuitPas> createState() => _NuitPasState();
}

class _NuitPasState extends State<NuitPas> {
  late int _v = widget.valeur;
  late final NuitDiffere<int> _differe = NuitDiffere((v) async {
    await widget.enregistre(v);
    if (mounted && !_differe.enAttente) setState(() => _v = widget.valeur);
  });

  @override
  void didUpdateWidget(NuitPas ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.valeur != widget.valeur && !_differe.enAttente) {
      _v = widget.valeur;
    }
  }

  @override
  void dispose() {
    // Après la fermeture de la page : elle ne doit plus se redessiner.
    scheduleMicrotask(_differe.vide);
    super.dispose();
  }

  /// La valeur d'à côté, ou rien au bout.
  int? _voisin(int sens) {
    if (widget.valeurs.isNotEmpty) {
      return sens > 0
          ? widget.valeurs.where((v) => v > _v).firstOrNull
          : widget.valeurs.where((v) => v < _v).lastOrNull;
    }
    final v = _v + sens * widget.pas;
    if (v < widget.min) return _v > widget.min ? widget.min : null;
    if (v > widget.max) return _v < widget.max ? widget.max : null;
    return v;
  }

  Widget _bouton(IconData icone, String dit, int sens) {
    final v = _voisin(sens);
    return Semantics(
      button: true,
      enabled: v != null,
      label: '$dit, ${widget.nom}',
      excludeSemantics: true,
      onTap: v == null ? null : () => _change(v),
      child: Tooltip(
        message: dit,
        child: NuitAppui(
          onTap: v == null ? null : () => _change(v),
          child: Opacity(
            opacity: v == null ? .35 : 1,
            child: SizedBox(
              width: 44,
              height: 46,
              child: Icon(icone, size: 24),
            ),
          ),
        ),
      ),
    );
  }

  void _change(int v) {
    setState(() => _v = v);
    _differe.change(v);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: _Mots(widget.nom, widget.dit(_v)),
              ),
            ),
            const SizedBox(width: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: NuitCouleurs.sol,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _bouton(NuitIcones.moins, 'Moins', -1),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 40),
                    child: Text(
                      widget.montre?.call(_v) ?? '$_v',
                      textAlign: TextAlign.center,
                      style: NuitTexte.texte.enDemi,
                    ),
                  ),
                  _bouton(NuitIcones.plus, 'Plus', 1),
                ],
              ),
            ),
          ],
        ),
      );
}
