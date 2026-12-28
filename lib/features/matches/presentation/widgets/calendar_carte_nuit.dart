import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/calendar_compact_row.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';

/// « Dimanche 3 janvier », à l'heure du club.
String nuitJourSemaine(DateTime d) => '${AppFormats.weekdayLong(d)} '
    '${AppFormats.dayOfMonth(d.toClub().day)} '
    '${AppFormats.monthLong(d).toLowerCase()}';

/// La couleur d'un rendez-vous : son fond, son bandeau, et le bas plus sombre.
enum CalendarGenreNuit {
  championnat(Color(0xFF0F2557), Color(0xFF1D3F8A), Color(0xFF091640)),
  amical(Color(0xFF1B4F7C), Color(0xFF27699F), Color(0xFF123A5E)),
  entreNous(Color(0xFF2A1B57), Color(0xFF4A3292), Color(0xFF1B103C)),
  evenement(Color(0xFF3D2F0A), Color(0xFF6A4C0B), Color(0xFF2A2006)),
  annule(Color(0xFF36141B), Color(0xFF742231), Color(0xFF250C11)),

  /// Un ancien match dont le type n'est pas connu.
  inconnu(Color(0xFF1F2733), Color(0xFF364152), Color(0xFF151B24));

  const CalendarGenreNuit(this.fond, this.bandeau, this.pied);

  /// Le trait entre le jour et l'heure : la même couleur, en clair.
  Color get trait => this == championnat
      ? const Color(0xFF55ACF5)
      : Color.lerp(bandeau, Colors.white, .5)!;
  final Color fond;
  final Color bandeau;
  final Color pied;

  static CalendarGenreNuit duMatch(
    String? type, {
    bool annule = false,
    bool archive = false,
  }) =>
      annule
          ? CalendarGenreNuit.annule
          : switch (type) {
              'entre_nous' => entreNous,
              'amical' => amical,
              'championnat' => championnat,
              _ => archive ? inconnu : championnat,
            };
}

/// Mesure les textes d'une carte sans l'afficher. Vaut pour une largeur et une
/// taille de texte : la carte et le calendrier s'en servent tous les deux, une
/// hauteur annoncée est donc toujours la hauteur affichée.
class CalendarMesuresNuit {
  CalendarMesuresNuit({required this.largeur, required this.echelle});

  final double largeur;
  final TextScaler echelle;

  /// La colonne de la date, à gauche de la carte, et l'espace qui la suit.
  late final double colonne = 84 * echelle.scale(18) / 18;
  static const ecart = 8.0;

  /// Ce qu'il reste à la carte à droite de la date. Nul quand il en reste trop
  /// peu (texte agrandi, tout petit téléphone) : la date passe dans la carte.
  late final CalendarMesuresNuit? carte =
      largeur - colonne - ecart < 240 * echelle.scale(18) / 18
          ? null
          : CalendarMesuresNuit(
              largeur: largeur - colonne - ecart,
              echelle: echelle,
            );

  final _deja = <(String, TextStyle, double), (Size, double)>{};

  (Size, double) _mesure(String t, TextStyle s, double max) =>
      _deja.putIfAbsent((t, s, max), () {
        final p = TextPainter(
          text: TextSpan(text: t, style: s),
          textDirection: TextDirection.ltr,
          textScaler: echelle,
        )..layout(maxWidth: math.max(0, max));
        final r = (p.size, p.minIntrinsicWidth);
        p.dispose();
        return r;
      });

  double hauteurDe(String t, TextStyle s, double max) =>
      _mesure(t, s, max).$1.height;

  /// Sur une seule ligne. Un point de marge : l'arrondi ne coupe rien.
  double largeurDe(String t, TextStyle s) =>
      _mesure(t, s, double.infinity).$1.width.ceilToDouble() + 1;

  /// Le morceau le plus long qui ne se coupe pas.
  double motDe(String t, TextStyle s) =>
      _mesure(t, s, double.infinity).$2.ceilToDouble() + 1;

  /// La plus petite largeur qui garde le même nombre de lignes : deux lignes
  /// de longueurs voisines plutôt qu'un mot seul sur la seconde.
  double equilibre(String t, TextStyle s, double max) {
    final h = hauteurDe(t, s, max);
    if (h <= hauteurDe('A', s, double.infinity)) return max;
    var bas = motDe(t, s);
    var haut = max;
    while (haut - bas > 2) {
      final milieu = (bas + haut) / 2;
      if (hauteurDe(t, s, milieu) <= h) {
        haut = milieu;
      } else {
        bas = milieu;
      }
    }
    return haut;
  }
}

/// Un rendez-vous du calendrier. À gauche, sa date ; à droite, le type en haut,
/// qui joue au milieu, dessous ce qu'on peut faire, puis l'adresse. Quand la
/// place manque, la date passe en haut de la carte.
///
/// Le jour, les noms, l'adresse et ce qu'ouvre un appui viennent de [ligne],
/// la même que dans l'ancien dessin.
class CalendarCarteNuit extends StatelessWidget {
  const CalendarCarteNuit({
    required this.ligne,
    required this.genre,
    this.type = '',
    this.nousAGauche = true,
    this.score,
    this.action,
    this.boutons = const [],
    super.key,
  });

  final CalendarCompactRow ligne;
  final CalendarGenreNuit genre;
  final String type;
  final bool nousAGauche;

  /// Nos buts, puis les leurs.
  final (int, int)? score;

  /// Sous les équipes : Présent et Absent, « En direct », une attente.
  final Widget? action;

  /// En bas à droite : la cloche, le crayon.
  final List<Widget> boutons;

  static final _fort = NuitTexte.texte.enFort;
  static final _nom = NuitTexte.texte.enDemi;
  static final _date = _nom.copyWith(height: 24 / 18, color: Colors.white);
  static final _type =
      NuitTexte.petit.copyWith(height: 18 / 15, color: const Color(0xFFE6ECF8));
  static final _typeSeul = _type.enDemi.copyWith(color: Colors.white);
  static final _vs = NuitTexte.petit.copyWith(color: Colors.white);
  static final _chiffres =
      NuitTexte.grand.copyWith(fontWeight: NuitTexte.fort, height: 27 / 24);
  static final _annule = NuitTexte.texte.enDemi;
  static final _adresse = NuitTexte.petit.copyWith(
    color: const Color(0xFFDBE3EC),
    decoration: TextDecoration.underline,
    decorationColor: const Color(0x66FFFFFF),
  );

  bool get _match => ligne.homeName != null && ligne.awayName != null;
  bool get _ouvre => ligne.onTap != null;
  String get _lieu => ligne.address?.trim() ?? '';
  bool get _pied => _lieu.isNotEmpty || boutons.isNotEmpty;

  String get _jour => nuitJourSemaine(ligne.when);
  String get _heure => ligne.showTime ? AppFormats.time(ligne.when) : '';

  /// Dans l'ordre du match : celui qui reçoit à gauche.
  String get _buts => nousAGauche
      ? '${score!.$1} – ${score!.$2}'
      : '${score!.$2} – ${score!.$1}';

  /// Lu par le lecteur d'écran ; à l'œil, la couleur du score suffit.
  String get _resultat => score!.$1 > score!.$2
      ? 'Victoire'
      : score!.$1 < score!.$2
          ? 'Défaite'
          : 'Nul';
  Color get _couleur => score!.$1 > score!.$2
      ? NuitCouleurs.gagne
      : score!.$1 == score!.$2
          ? NuitCouleurs.nul
          // Le fond des amicaux est plus clair : le rouge aussi.
          : genre == CalendarGenreNuit.amical
              ? const Color(0xFFFFB0B6)
              : NuitCouleurs.perdu;

  // ---- les mesures ----

  /// La place du chevron, à droite du bandeau.
  double get _chevron => _ouvre ? 32 : NuitMesures.marge;

  double _largeurBandeau(CalendarMesuresNuit m) =>
      m.largeur - NuitMesures.marge - _chevron;

  /// Le type passe sous la date quand la ligne est trop courte.
  bool _bandeauSimple(CalendarMesuresNuit m) =>
      m.largeurDe(_jour, _fort) +
          (_heure.isEmpty ? 0 : 10 + m.largeurDe(_heure, _fort)) +
          (type.isEmpty ? 0 : 10 + m.largeurDe(type, _type)) <=
      _largeurBandeau(m);

  String get _quand => _heure.isEmpty ? _jour : '$_jour   $_heure';

  double _hauteurBandeau(CalendarMesuresNuit m, {required bool dateAGauche}) {
    final l = _largeurBandeau(m);
    if (dateAGauche) {
      // « Match entre nous » se dit déjà au milieu.
      if (type.isEmpty) return 0;
      return math.max(34, 12 + m.hauteurDe(type, _typeSeul, l));
    }
    return math.max(
      36,
      10 +
          (_bandeauSimple(m)
              ? m.hauteurDe(_jour, _fort, l)
              : m.hauteurDe(_quand, _fort, l) +
                  (type.isEmpty ? 0 : m.hauteurDe(type, _type, l))),
    );
  }

  bool get _ecusson => ClubRules.showCrestInFixtures;

  Size _milieu(CalendarMesuresNuit m) {
    Size t(String t, TextStyle s) =>
        Size(m.largeurDe(t, s), m.hauteurDe(t, s, double.infinity));
    if (ligne.strikeTitle) return t('Annulé', _annule);
    if (score == null) return t('VS', _vs);
    return t(_buts, _chiffres);
  }

  /// La place de chaque équipe : la moitié, sauf si l'une en veut plus et que
  /// l'autre peut lui en laisser.
  double _placeEquipe(CalendarMesuresNuit m, {required bool gauche}) {
    final tout = m.largeur - 28 - 24 - _milieu(m).width;
    double besoin(bool g) =>
        m.largeurDe(g ? ligne.homeName! : ligne.awayName!, _nom) +
        (_ecusson && g == nousAGauche ? 37 : 0);
    final (moi, lui) = (besoin(gauche), besoin(!gauche));
    final moitie = tout / 2;
    if (moi > moitie && lui < moitie) return math.min(moi, tout - lui);
    if (lui > moitie && moi < moitie) return math.max(moi, tout - lui);
    return moitie;
  }

  /// La largeur de notre écusson : il se serre quand notre nom est long, pour
  /// que le nom garde ses deux lignes.
  double _largeurEcusson(CalendarMesuresNuit m, double place) {
    final nom =
        m.largeurDe(nousAGauche ? ligne.homeName! : ligne.awayName!, _nom);
    final trop = nom + 9 + 28 - place;
    return trop <= 0 ? 28 : (28 - trop * 28 / (nom + 28)).clamp(14.0, 28.0);
  }

  /// La place d'un nom dans [place], une fois l'écusson posé.
  double _reste(CalendarMesuresNuit m, double place, {required bool nous}) =>
      _ecusson && nous ? place - 9 - _largeurEcusson(m, place) : place;

  double _placeNom(CalendarMesuresNuit m, {required bool gauche}) =>
      _reste(m, _placeEquipe(m, gauche: gauche), nous: gauche == nousAGauche);

  /// Texte agrandi : les équipes l'une sous l'autre plutôt qu'un mot coupé.
  bool _empile(CalendarMesuresNuit m) =>
      m.motDe(ligne.homeName!, _nom) > _placeNom(m, gauche: true) ||
      m.motDe(ligne.awayName!, _nom) > _placeNom(m, gauche: false);

  double _placeSeul(CalendarMesuresNuit m) =>
      m.largeur -
      28 -
      (score == null ? 0 : 12 + m.largeurDe(_buts, _chiffres)) -
      // Sans bandeau, le chevron est sur cette ligne.
      (type.isEmpty && _ouvre ? 24 : 0);

  double _hauteurQui(CalendarMesuresNuit m) {
    double nom(String n, double l, bool nous) =>
        math.max(_ecusson && nous ? 34.0 : 0.0, m.hauteurDe(n, _nom, l));
    final double h;
    if (!_match) {
      h = math.max(
        m.hauteurDe(ligne.title, _nom, _placeSeul(m)),
        score == null ? 0 : m.hauteurDe(_buts, _chiffres, double.infinity),
      );
    } else if (_empile(m)) {
      double l(bool nous) => _reste(m, m.largeur - 28, nous: nous);
      h = nom(ligne.homeName!, l(nousAGauche), nousAGauche) +
          nom(ligne.awayName!, l(!nousAGauche), !nousAGauche) +
          _milieu(m).height +
          8;
    } else {
      h = [
        nom(ligne.homeName!, _placeNom(m, gauche: true), nousAGauche),
        nom(ligne.awayName!, _placeNom(m, gauche: false), !nousAGauche),
        _milieu(m).height,
      ].reduce(math.max);
    }
    return math.max(60, h + 16);
  }

  double _placeAdresse(CalendarMesuresNuit m) =>
      m.largeur - 12 - 22 - 8 - 8 - boutons.length * 52;

  double _hauteurPied(CalendarMesuresNuit m) => !_pied
      ? 0
      : [
          46.0,
          if (boutons.isNotEmpty) 54.0,
          if (_lieu.isNotEmpty)
            12 + m.hauteurDe(_lieu, _adresse, _placeAdresse(m)),
        ].reduce(math.max);

  /// La hauteur exacte d'une carte sans [action] : le calendrier range ainsi
  /// des centaines d'anciens matchs sans les construire.
  double hauteur(CalendarMesuresNuit m) {
    assert(action == null, 'Une réponse a sa propre hauteur.');
    final droite = m.carte;
    final c = droite ?? m;
    final h = _hauteurBandeau(c, dateAGauche: droite != null) +
        _hauteurQui(c) +
        _hauteurPied(c);
    return droite == null ? h : math.max(h, _hauteurDate(m));
  }

  double get _hauteurTrait => _heure.isEmpty ? 0 : 19;

  double _hauteurDate(CalendarMesuresNuit m) =>
      16 +
      _hauteurTrait +
      m.hauteurDe('A', _date, double.infinity) * (_heure.isEmpty ? 2 : 3);

  // ---- le dessin ----

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final m = CalendarMesuresNuit(
            largeur: c.maxWidth,
            echelle: MediaQuery.textScalerOf(context),
          );
          final droite = m.carte;
          if (droite == null) return _carte(context, m, _hauteurQui(m));
          // La carte n'est jamais plus basse que sa date.
          final reste = _hauteurDate(m) -
              _hauteurBandeau(droite, dateAGauche: true) -
              _hauteurPied(droite);
          final qui = _hauteurQui(droite);
          return Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(
                  left: m.colonne + CalendarMesuresNuit.ecart,
                ),
                child: _carte(
                  context,
                  droite,
                  action == null ? math.max(qui, reste) : qui,
                  dateAGauche: true,
                ),
              ),
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: m.colonne,
                child: _colonneDate(),
              ),
            ],
          );
        },
      );

  /// « Jeudi / 7 janvier », un trait, « 20h30 ». Lue avec la carte.
  Widget _colonneDate() {
    final espace = _jour.indexOf(' ');
    Widget mot(String t) => FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(t, style: _date, softWrap: false),
        );
    return ExcludeSemantics(
      child: Material(
        color: genre.bandeau,
        borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: ligne.onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                mot(_jour.substring(0, espace)),
                mot(_jour.substring(espace + 1)),
                if (_heure.isNotEmpty) ...[
                  Container(
                    width: 42,
                    height: 3,
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    color: genre.trait,
                  ),
                  mot(_heure),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _carte(
    BuildContext context,
    CalendarMesuresNuit m,
    double hauteurQui, {
    bool dateAGauche = false,
  }) {
    final hautBandeau = _hauteurBandeau(m, dateAGauche: dateAGauche);
    final haut = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hautBandeau > 0)
          SizedBox(
            height: hautBandeau,
            child: dateAGauche ? _bandeauType() : _bandeau(m),
          ),
        SizedBox(
          height: hauteurQui,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: NuitMesures.marge,
              vertical: 8,
            ),
            child: _qui(m, chevron: hautBandeau == 0),
          ),
        ),
      ],
    );
    return Material(
      color: genre.fond,
      borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          MergeSemantics(
            child: Semantics(
              button: _ouvre ? true : null,
              label: dateAGauche ? _quand : null,
              child: _ouvre ? InkWell(onTap: ligne.onTap, child: haut) : haut,
            ),
          ),
          if (action != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: action,
            ),
          if (_pied) SizedBox(height: _hauteurPied(m), child: _bas(context)),
        ],
      ),
    );
  }

  Widget _bandeauType() => Ink(
        color: genre.bandeau,
        child: Padding(
          padding: EdgeInsets.only(
            left: NuitMesures.marge,
            right: _ouvre ? 8 : NuitMesures.marge,
          ),
          child: Row(
            children: [
              Expanded(child: Text(type, style: _typeSeul)),
              if (_ouvre) ...[
                const SizedBox(width: 4),
                const Icon(NuitIcones.suiv, size: 20),
              ],
            ],
          ),
        ),
      );

  Widget _bandeau(CalendarMesuresNuit m) => Ink(
        color: genre.bandeau,
        child: Padding(
          padding: EdgeInsets.only(
            left: NuitMesures.marge,
            right: _ouvre ? 8 : NuitMesures.marge,
          ),
          child: Row(
            children: [
              Expanded(
                child: _bandeauSimple(m)
                    ? Row(
                        children: [
                          Text(_jour, style: _fort),
                          if (_heure.isNotEmpty) ...[
                            const SizedBox(width: 10),
                            Text(_heure, style: _fort),
                          ],
                          Expanded(
                            child: Text(
                              type,
                              style: _type,
                              textAlign: TextAlign.right,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_quand, style: _fort),
                          if (type.isNotEmpty) Text(type, style: _type),
                        ],
                      ),
              ),
              if (_ouvre) ...[
                const SizedBox(width: 4),
                const Icon(NuitIcones.suiv, size: 20),
              ],
            ],
          ),
        ),
      );

  Widget _entre() {
    if (ligne.strikeTitle) {
      return Text(
        'Annulé',
        style: _annule.copyWith(color: NuitCouleurs.non),
      );
    }
    if (score == null) return Text('VS', style: _vs);
    return Text(
      _buts,
      semanticsLabel: '$_buts, $_resultat',
      style: _chiffres.copyWith(color: _couleur),
    );
  }

  Widget _qui(CalendarMesuresNuit m, {required bool chevron}) {
    final style = ligne.strikeTitle
        ? _nom.copyWith(
            color: NuitCouleurs.gris,
            decoration: TextDecoration.lineThrough,
            decorationColor: NuitCouleurs.gris,
          )
        : _nom;
    if (!_match) {
      return Row(
        children: [
          Expanded(child: Text(ligne.title, style: style)),
          if (score != null) ...[
            const SizedBox(width: 12),
            Text(_buts, style: _chiffres),
          ],
          if (chevron && _ouvre) ...[
            const SizedBox(width: 4),
            const Icon(NuitIcones.suiv, size: 20),
          ],
        ],
      );
    }
    final empile = _empile(m);
    Widget equipe(String nom, {required bool gauche}) {
      final nous = _ecusson && gauche == nousAGauche;
      final droite = !gauche && !empile;
      final large = empile ? m.largeur - 28 : _placeEquipe(m, gauche: gauche);
      final place = _reste(m, large, nous: nous);
      final ecusson = !nous
          ? const SizedBox.shrink()
          : ExcludeSemantics(
              child: Image(
                image: ClubIdentity.crestImage,
                width: _largeurEcusson(m, large),
                height: 34,
                fit: BoxFit.contain,
              ),
            );
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (nous && !droite) ...[ecusson, const SizedBox(width: 9)],
          SizedBox(
            width: math.min(place, m.equilibre(nom, _nom, place)),
            child: Text(
              nom,
              style: style,
              textAlign: empile ? TextAlign.left : TextAlign.center,
            ),
          ),
          if (nous && droite) ...[const SizedBox(width: 9), ecusson],
        ],
      );
    }

    final a = equipe(ligne.homeName!, gauche: true);
    final b = equipe(ligne.awayName!, gauche: false);
    if (empile) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          a,
          const SizedBox(height: 4),
          _entre(),
          const SizedBox(height: 4),
          b,
        ],
      );
    }
    return Row(
      children: [
        a,
        // Au milieu de ce qui reste entre les deux noms.
        Expanded(child: Center(child: _entre())),
        b,
      ],
    );
  }

  Widget _bas(BuildContext context) => Ink(
        color: genre.pied,
        child: Row(
          children: [
            Expanded(
              child: _lieu.isEmpty
                  ? const SizedBox.shrink()
                  : Semantics(
                      button: true,
                      child: InkWell(
                        onTap: ligne.onAddressTap ??
                            () => showMatchAddressSheet(context, _lieu),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 6, 8, 6),
                          child: Row(
                            children: [
                              const Icon(
                                NuitIcones.locationOn,
                                size: 22,
                                color: Color(0xFFDBE3EC),
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(_lieu, style: _adresse)),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
            for (final b in boutons)
              Padding(padding: const EdgeInsets.only(right: 6), child: b),
          ],
        ),
      );
}

/// Un petit bouton noir au bas d'une carte ; rouge quand il est allumé.
///
/// [dessous] : un bouton d'ailleurs, qui garde son travail et ses mots pour le
/// lecteur d'écran. Seul son dessin est remplacé.
class CalendarBoutonNuit extends StatelessWidget {
  const CalendarBoutonNuit(
    this.icone, {
    this.allume = false,
    this.nom,
    this.onTap,
    this.dessous,
    super.key,
  }) : assert(dessous != null || nom != null, 'Un bouton a un nom.');

  final IconData icone;
  final bool allume;
  final String? nom;
  final VoidCallback? onTap;
  final Widget? dessous;

  @override
  Widget build(BuildContext context) {
    final dessin = DecoratedBox(
      decoration: BoxDecoration(
        color: allume ? NuitCouleurs.rouge : NuitCouleurs.sol,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Center(child: Icon(icone, size: 23, color: NuitCouleurs.encre)),
    );
    return SizedBox.square(
      dimension: 46,
      child: dessous == null
          ? Semantics(
              container: true,
              button: true,
              label: nom,
              child: Tooltip(
                message: nom,
                excludeFromSemantics: true,
                child: NuitAppui(
                  echelle: .9,
                  onTap: onTap,
                  child: ExcludeSemantics(child: dessin),
                ),
              ),
            )
          : Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(child: dessin),
                Opacity(
                  opacity: 0,
                  alwaysIncludeSemantics: true,
                  child: dessous,
                ),
              ],
            ),
    );
  }
}

/// Une attente ou une absence, écrite à la place des boutons.
class CalendarNoteNuit extends StatelessWidget {
  const CalendarNoteNuit(this.icone, this.texte,
      {required this.fond, super.key});

  final IconData icone;
  final String texte;
  final Color fond;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: fond,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icone, size: 22),
            const SizedBox(width: 8),
            Flexible(child: Text(texte, style: NuitTexte.texte)),
          ],
        ),
      );
}
