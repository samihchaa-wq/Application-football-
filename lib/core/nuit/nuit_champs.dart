import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:petit_filet/core/nuit/nuit_boites.dart';
import 'package:petit_filet/core/nuit/nuit_boutons.dart';
import 'package:petit_filet/core/nuit/nuit_bulles.dart';
import 'package:petit_filet/core/nuit/nuit_icones.dart';
import 'package:petit_filet/core/nuit/nuit_style.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/utils/server_clock.dart';

/// Le nom et l'aide au-dessus, le champ, puis l'erreur dessous.
class NuitCadre extends StatelessWidget {
  const NuitCadre({
    required this.nom,
    required this.child,
    this.aide,
    this.erreur,
    super.key,
  });

  final String nom;
  final Widget child;
  final String? aide;
  final String? erreur;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Lu avec le champ lui-même : pas deux fois.
          ExcludeSemantics(child: Text(nom, style: NuitTexte.texte)),
          if (aide != null) ...[
            const SizedBox(height: 6),
            Text(aide!, style: NuitTexte.petit.enGris),
          ],
          const SizedBox(height: 6),
          child,
          if (erreur case final mot?) ...[
            const SizedBox(height: 6),
            Semantics(
              liveRegion: true,
              child: Text(
                mot,
                style: NuitTexte.petit.copyWith(color: NuitCouleurs.non),
              ),
            ),
          ],
        ],
      );
}

/// Un champ où l'on écrit. Sans [erreur], celle du [validateur] s'affiche.
class NuitChamp extends StatelessWidget {
  const NuitChamp({
    required this.nom,
    this.controleur,
    this.aide,
    this.erreur,
    this.exemple,
    this.actif = true,
    this.lignes = 1,
    this.grandit = false,
    this.max,
    this.clavier,
    this.majuscules = TextCapitalization.none,
    this.action,
    this.remplissage,
    this.formats,
    this.cache = false,
    this.fin,
    this.debut,
    this.focus,
    this.autofocus = false,
    this.validateur,
    this.valideQuand,
    this.surChange,
    this.surEnvoi,
    this.champKey,
    this.leger = false,
    this.compte,
    this.interligne,
    super.key,
  });

  final String nom;
  final TextEditingController? controleur;
  final String? aide;
  final String? erreur;
  final String? exemple;
  final bool actif;

  /// Plus d'une ligne : le champ grandit avec le texte.
  final int lignes;

  /// Une seule ligne au départ, qui grandit avec un long texte.
  final bool grandit;
  final int? max;
  final TextInputType? clavier;
  final TextCapitalization majuscules;
  final TextInputAction? action;
  final Iterable<String>? remplissage;
  final List<TextInputFormatter>? formats;

  /// Un mot de passe.
  final bool cache;
  final Widget? fin;
  final Widget? debut;
  final FocusNode? focus;
  final bool autofocus;
  final FormFieldValidator<String>? validateur;
  final AutovalidateMode? valideQuand;
  final ValueChanged<String>? surChange;
  final ValueChanged<String>? surEnvoi;

  /// La clé du champ lui-même, pour les essais.
  final Key? champKey;

  /// Sans cadre, le nom en gris : dans une feuille du match.
  final bool leger;

  /// Sous le champ, à droite : la place qui reste.
  final String? compte;

  /// La hauteur d'une ligne, dans un long message.
  final double? interligne;

  /// Sous le champ, aligné sur son nom.
  static Widget _mot(String mot) => Transform.translate(
        offset: const Offset(-NuitMesures.marge, 0),
        child: Padding(
          // Flutter en laisse déjà 4 : 6 en tout.
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            mot,
            style: NuitTexte.petit.copyWith(color: NuitCouleurs.non),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Text(
              nom,
              style: leger ? NuitTexte.texte.enGris : NuitTexte.texte,
            ),
          ),
          if (aide != null) ...[
            const SizedBox(height: 6),
            Text(aide!, style: NuitTexte.petit.enGris),
          ],
          SizedBox(height: leger ? 4 : 6),
          Semantics(
            label: nom,
            child: TextFormField(
              key: champKey,
              controller: controleur,
              enabled: actif,
              minLines: lignes > 1 || grandit ? lignes : null,
              maxLines: lignes > 1 || grandit ? lignes + 6 : 1,
              keyboardType: clavier,
              textCapitalization: majuscules,
              textInputAction: action,
              autofillHints: remplissage,
              obscureText: cache,
              autocorrect: !cache,
              enableSuggestions: !cache,
              focusNode: focus,
              autofocus: autofocus,
              validator: validateur,
              autovalidateMode: valideQuand,
              onChanged: surChange,
              onFieldSubmitted: surEnvoi,
              // Flutter refuse les deux à la fois.
              errorBuilder: erreur == null ? (_, mot) => _mot(mot) : null,
              inputFormatters: [
                if (max != null) LengthLimitingTextInputFormatter(max),
                ...?formats,
              ],
              style: interligne == null
                  ? NuitTexte.texte
                  : NuitTexte.texte.copyWith(height: interligne! / 18),
              decoration: InputDecoration(
                hintText: exemple,
                // Aligné sur le nom du champ, pas sur son texte.
                error: erreur == null ? null : _mot(erreur!),
                suffixIcon: fin,
                prefixIcon: debut,
                contentPadding: leger
                    ? const EdgeInsets.symmetric(
                        horizontal: NuitMesures.marge,
                        vertical: 14.5,
                      )
                    : lignes > 1
                        ? const EdgeInsets.symmetric(
                            horizontal: NuitMesures.marge,
                            vertical: 12,
                          )
                        : null,
                enabledBorder: leger ? _nu : null,
                disabledBorder: leger ? _nu : null,
              ),
            ),
          ),
          if (compte != null) ...[
            const SizedBox(height: 5),
            Text(
              compte!,
              textAlign: TextAlign.right,
              style: NuitTexte.petit.enGris,
            ),
          ],
        ],
      );

  static final _nu = OutlineInputBorder(
    gapPadding: 0,
    borderSide: BorderSide.none,
    borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
  );
}

/// Un champ qu'on ne tape pas : le toucher ouvre un choix (un jour, une heure,
/// une équipe…).
class NuitValeur extends StatelessWidget {
  const NuitValeur({
    required this.nom,
    required this.valeur,
    required this.onTap,
    this.icone = NuitIcones.bas,
    this.aide,
    this.erreur,
    this.vide = false,
    super.key,
  });

  final String nom;
  final String valeur;

  /// Rien n'est encore choisi : [valeur] est une invitation, en gris.
  final bool vide;
  final IconData icone;
  final String? aide;
  final String? erreur;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => NuitCadre(
        nom: nom,
        aide: aide,
        erreur: erreur,
        child: Semantics(
          container: true,
          button: true,
          enabled: onTap != null,
          label: '$nom : $valeur',
          excludeSemantics: true,
          onTap: onTap,
          child: NuitAppui(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.fromLTRB(14, 6, 10, 6),
              decoration: BoxDecoration(
                color: NuitCouleurs.sol,
                borderRadius: BorderRadius.circular(NuitMesures.rayonBouton),
                border: Border.all(
                  color:
                      erreur == null ? NuitCouleurs.bord : NuitCouleurs.perdu,
                  width: erreur == null ? 2 : 3,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      valeur,
                      style: vide ? NuitTexte.texte.enGris : NuitTexte.texte,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(icone, size: 22, color: NuitCouleurs.gris),
                ],
              ),
            ),
          ),
        ),
      );
}

const nuitMois = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];
const _jours = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

/// « 13 février », « 1er mars 2027 » si l'année n'est pas celle en cours.
String nuitJourEnMots(DateTime d, {bool annee = false}) =>
    _jourEnMots(d, annee || d.year != ServerClock.now().toClub().year);

/// L'année ne se dit que si elle peut tromper : pas pour janvier prochain, oui
/// pour il y a deux ans.
bool nuitAnneeEvidente(DateTime d) {
  final ici = ServerClock.now().toClub();
  final dans = DateTime(d.year, d.month, d.day)
      .difference(DateTime(ici.year, ici.month, ici.day))
      .inDays;
  return d.year == ici.year || (dans >= 0 && dans < 240);
}

/// Ce qui s'ouvre avant un match, et quand. [heure] : « 12h00 ».
String nuitOuverture(DateTime d, String heure, {required bool pronos}) =>
    '${pronos ? 'Les présences et les pronos' : 'Les présences'} ouvrent le '
    '${nuitJourDeMatch(d)} à\u00A0$heure';

/// Le jour d'un match, sans son année s'il est à moins de six mois : en janvier,
/// celui de décembre se comprend tout seul.
String nuitJourDeMatch(DateTime d, {DateTime? maintenant}) {
  final la = maintenant ?? ServerClock.now().toClub();
  return _jourEnMots(
    d,
    d.year != la.year && d.difference(la).inDays.abs() > 180,
  );
}

String _jourEnMots(DateTime d, bool annee) => '${d.day == 1 ? '1er' : d.day} '
    '${nuitMois[d.month - 1]}'
    '${annee ? ' ${d.year}' : ''}';

/// Un mois, dont on choisit un jour. Avec une période, elle se voit en entier.
class NuitMois extends StatefulWidget {
  const NuitMois({
    required this.titre,
    required this.valeur,
    required this.premier,
    required this.dernier,
    required this.surChoix,
    required this.surAnnule,
    this.periode,
    this.anneeSiUtile = false,
    super.key,
  });

  final String titre;

  /// Pour un match, l'année de janvier prochain se comprend toute seule.
  final bool anneeSiUtile;

  /// Rien : aucun jour n'est choisi d'avance.
  final DateTime? valeur;
  final DateTime premier;
  final DateTime dernier;
  final ValueChanged<DateTime> surChoix;
  final VoidCallback surAnnule;

  /// La période qu'aurait ce jour, une fois choisi.
  final (DateTime, DateTime) Function(DateTime)? periode;

  @override
  State<NuitMois> createState() => _NuitMoisState();
}

class _NuitMoisState extends State<NuitMois> {
  late final _premier = DateUtils.dateOnly(widget.premier);
  late final _dernier = DateUtils.dateOnly(widget.dernier);
  late DateTime? _pris =
      widget.valeur == null ? null : _borne(DateUtils.dateOnly(widget.valeur!));
  late DateTime _vu = DateUtils.dateOnly(
    (_pris ?? _borne(ServerClock.now().toClub())).copyWith(day: 1),
  );
  int _sens = 1;

  DateTime _borne(DateTime d) => d.isBefore(_premier)
      ? _premier
      : d.isAfter(_dernier)
          ? _dernier
          : d;

  void _change(int sens) => setState(() {
        _sens = sens;
        _vu = DateTime(_vu.year, _vu.month + sens);
      });

  @override
  Widget build(BuildContext context) {
    final avant = _vu.isAfter(DateTime(_premier.year, _premier.month));
    final apres = _vu.isBefore(DateTime(_dernier.year, _dernier.month));
    final nom = '${nuitMois[_vu.month - 1]} ${_vu.year}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(widget.titre, style: NuitTexte.grand),
        ),
        const SizedBox(height: 8),
        NuitDeborde(
          cote: 8,
          haut: 0,
          bas: 0,
          child: Row(
            children: [
              NuitIcone(
                NuitIcones.prec,
                nom: 'Mois d’avant',
                onTap: avant ? () => _change(-1) : null,
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    nom[0].toUpperCase() + nom.substring(1),
                    textAlign: TextAlign.center,
                    style: NuitTexte.texte.enDemi,
                  ),
                ),
              ),
              NuitIcone(
                NuitIcones.suiv,
                nom: 'Mois d’après',
                onTap: apres ? () => _change(1) : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        NuitDeborde(
          cote: 7,
          haut: 0,
          bas: 0,
          child: AnimatedSwitcher(
            duration: NuitMouvement.dureeDe(
              context,
              const Duration(milliseconds: 300),
            ),
            switchInCurve: NuitMouvement.doux,
            switchOutCurve: const Threshold(1),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(
                  begin: child.key == ValueKey(_vu)
                      ? Offset(.07 * _sens, 0)
                      : Offset.zero,
                  end: Offset.zero,
                ).animate(a),
                child: child,
              ),
            ),
            layoutBuilder: (actuel, _) => actuel ?? const SizedBox.shrink(),
            child: KeyedSubtree(key: ValueKey(_vu), child: _grille()),
          ),
        ),
        const SizedBox(height: 20),
        NuitDuo(
          NuitBouton.noir('Annuler', onTap: widget.surAnnule),
          NuitBouton.rouge(
            _pris == null ? 'Choisis un jour' : 'Choisir le ${_mots(_pris!)}',
            onTap: _pris == null ? null : () => widget.surChoix(_pris!),
          ),
        ),
      ],
    );
  }

  String _mots(DateTime d) => widget.anneeSiUtile
      ? _jourEnMots(d, !nuitAnneeEvidente(d))
      : nuitJourEnMots(d);

  Widget _grille() {
    final n = DateUtils.getDaysInMonth(_vu.year, _vu.month);
    final vide = _vu.weekday - 1;
    final pris = _pris;
    final (du, au) = pris == null
        ? (null, null)
        : widget.periode?.call(pris) ?? (pris, pris);
    Widget jour(int i) {
      final j = i - vide + 1;
      if (j < 1 || j > n) return const SizedBox(height: 46);
      final d = DateTime(_vu.year, _vu.month, j);
      final possible = !d.isBefore(_premier) && !d.isAfter(_dernier);
      final choisi = d == pris;
      final dans = du != null && du != au && !d.isBefore(du) && !d.isAfter(au!);
      return Semantics(
        container: true,
        button: true,
        selected: choisi,
        enabled: possible,
        label: _mots(d),
        excludeSemantics: true,
        onTap: possible ? () => setState(() => _pris = d) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: possible ? () => setState(() => _pris = d) : null,
          child: Container(
            height: 46,
            margin: EdgeInsets.zero,
            alignment: Alignment.center,
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: dans ? NuitTeinte.ardoise.bandeau : null,
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(d == du ? 20 : 0),
                  right: Radius.circular(d == au ? 20 : 0),
                ),
              ),
              child: Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: choisi ? NuitCouleurs.rouge : null,
                ),
                child: Text(
                  '$j',
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.4),
                  style: choisi
                      ? NuitTexte.texte.enDemi.enChiffres
                          .copyWith(color: Colors.white)
                      : possible
                          ? NuitTexte.texte.enChiffres
                          : NuitTexte.texte.enChiffres
                              .copyWith(color: const Color(0xFF8B96A3)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (final j in _jours)
              Expanded(
                child: Text(
                  j[0],
                  semanticsLabel: j,
                  textAlign: TextAlign.center,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.4),
                  style: NuitTexte.petit.enGris.copyWith(height: 26 / 15),
                ),
              ),
          ],
        ),
        for (var s = 0; s < (vide + n + 6) ~/ 7; s++)
          Row(
            children: [
              for (var i = 0; i < 7; i++) Expanded(child: jour(s * 7 + i)),
            ],
          ),
      ],
    );
  }
}

/// Le choix d'un jour, dans une feuille à lui. Remplace `showDatePicker`.
Future<DateTime?> nuitJour(
  BuildContext context, {
  required String titre,
  required DateTime? valeur,
  required DateTime premier,
  required DateTime dernier,
}) =>
    nuitFeuilleLibre<DateTime>(
      context,
      contenu: (context) => NuitMois(
        titre: titre,
        anneeSiUtile: true,
        valeur: valeur,
        premier: premier,
        dernier: dernier,
        surAnnule: () => Navigator.pop(context),
        surChoix: (d) => Navigator.pop(context, d),
      ),
    );

/// Un mot de passe, avec l'œil pour le voir.
class NuitMotDePasse extends StatefulWidget {
  const NuitMotDePasse({
    required this.nom,
    required this.controleur,
    this.neuf = false,
    this.sansRemplissage = false,
    this.aide,
    this.erreur,
    this.actif = true,
    this.action = TextInputAction.next,
    this.surChange,
    this.surEnvoi,
    this.validateur,
    this.champKey,
    super.key,
  });

  final String nom;
  final TextEditingController controleur;

  /// Un mot de passe à inventer, pas celui du compte.
  final bool neuf;

  /// Le gestionnaire de mots de passe ne remplit pas ce champ.
  final bool sansRemplissage;
  final String? aide;
  final String? erreur;
  final bool actif;
  final TextInputAction action;
  final ValueChanged<String>? surChange;
  final ValueChanged<String>? surEnvoi;
  final FormFieldValidator<String>? validateur;
  final Key? champKey;

  @override
  State<NuitMotDePasse> createState() => _NuitMotDePasseState();
}

class _NuitMotDePasseState extends State<NuitMotDePasse> {
  bool _cache = true;

  @override
  Widget build(BuildContext context) => NuitChamp(
        champKey: widget.champKey,
        nom: widget.nom,
        controleur: widget.controleur,
        aide: widget.aide,
        erreur: widget.erreur,
        actif: widget.actif,
        action: widget.action,
        cache: _cache,
        clavier: TextInputType.visiblePassword,
        remplissage: widget.sansRemplissage
            ? null
            : [
                widget.neuf
                    ? AutofillHints.newPassword
                    : AutofillHints.password,
              ],
        validateur: widget.validateur,
        surChange: widget.surChange,
        surEnvoi: widget.surEnvoi,
        fin: IconButton(
          tooltip:
              _cache ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
          onPressed: () => setState(() => _cache = !_cache),
          icon: Icon(
            _cache ? NuitIcones.oeil : NuitIcones.oeilNon,
            size: 24,
            color: NuitCouleurs.encre,
          ),
        ),
      );
}
