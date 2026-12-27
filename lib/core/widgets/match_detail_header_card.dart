import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/theme/pf_card_border.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/calendar_scoreline.dart';
import 'package:petit_filet/core/widgets/match_address_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Libellé court du type de match, identique à celui des cartes du
/// calendrier : « Amical », « Championnat · J22 », « Match entre nous ».
String calendarMatchTypeLabel(String? matchType, int? championshipRound) {
  return switch (matchType) {
    'entre_nous' => 'Match entre nous',
    'amical' => 'Amical',
    _ => championshipRound == null
        ? 'Championnat'
        : 'Championnat · J$championshipRound',
  };
}

/// En-tête d'une fiche de match, au même gabarit que la carte du calendrier
/// (« Défilé ») : bandeau date • heure • type, affiche sur une ligne (score
/// une fois le match terminé, « VS » avant), puis adresse cliquable. La
/// couleur suit le type de match, comme dans le calendrier.
///
/// Homme du match, buteurs et passeurs se lisent sur le terrain juste en
/// dessous : l'en-tête ne les répète pas. Seul le lien vers le vote HDM en
/// cours y reste. Les informations absentes de la source sont omises.
class MatchDetailHeaderCard extends StatelessWidget {
  const MatchDetailHeaderCard({
    super.key,
    required this.homeName,
    required this.awayName,
    required this.ownIsHome,
    required this.kickoffAt,
    this.showTime = true,
    this.matchType,
    this.typeLabel,
    this.homeScore,
    this.awayScore,
    this.finished = false,
    this.unknownTypeAsFinished = false,
    this.address,
    this.motmActionLabel,
    this.onMotmTap,
    this.compact = false,
  });

  final String homeName;
  final String awayName;
  final bool ownIsHome;
  final DateTime kickoffAt;
  final bool showTime;

  /// « championnat », « amical » ou « entre_nous » : choisit la couleur.
  final String? matchType;
  final String? typeLabel;
  final int? homeScore;
  final int? awayScore;
  final bool finished;

  /// Archive sans type connu : carte grise plutôt que bleu championnat.
  final bool unknownTypeAsFinished;
  final String? address;
  final String? motmActionLabel;
  final VoidCallback? onMotmTap;

  /// En-tête des fiches de match : plus serré, noms et écusson plus petits
  /// (identiques sur toutes les fiches), et aucun texte coupé par « … » :
  /// un nom ou une adresse trop longs passent simplement à la ligne.
  final bool compact;

  /// Taille des noms d'équipes et du score dans l'en-tête compact.
  static const double compactNameSize = 15;

  /// Taille de l'écusson du club dans l'en-tête compact.
  static const double compactCrestSize = 24;

  bool get _isInternal => matchType == 'entre_nous';

  @override
  Widget build(BuildContext context) {
    final cleanAddress = address?.trim();
    final cleanMotmAction = motmActionLabel?.trim();
    final showMotmAction = cleanMotmAction != null &&
        cleanMotmAction.isNotEmpty &&
        onMotmTap != null;
    if (NouveauDesign.actif) {
      return _FenetreNuit(
        card: this,
        adresse: cleanAddress ?? '',
        vote: showMotmAction ? cleanMotmAction : null,
      );
    }
    final surface = CalendarCardPalette.matchSurface(
      matchType,
      unknownAsFinished: unknownTypeAsFinished,
    );
    final border = CalendarCardPalette.matchBorder(
      matchType,
      unknownAsFinished: unknownTypeAsFinished,
    );
    final hasScores = finished && homeScore != null && awayScore != null;

    return Card(
      margin: EdgeInsets.zero,
      color: surface,
      shape: PfCardBorder(
          radius: 20, borderColor: border, borderWidth: 1.3, flat: true),
      clipBehavior: Clip.antiAlias,
      child: CalendarCardSections(
        bandVerticalPadding: compact ? 6 : CalendarCardSpacing.band,
        // Avec la ligne « Vote… » (cible de 48 px), on réduit les marges du
        // corps pour ne pas gaspiller de hauteur.
        bodyVerticalPadding:
            compact ? (showMotmAction ? 2 : 10) : CalendarCardSpacing.vertical,
        header: CalendarDateLine(
          kickoffAt: kickoffAt,
          showTime: showTime,
          // Un match entre nous l'annonce déjà au centre de la carte.
          label: _isInternal && !hasScores ? null : typeLabel,
          limitLines: !compact,
        ),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isInternal && !hasScores)
              CalendarCenteredTitle(
                'Match entre nous',
                fontSize:
                    compact ? compactNameSize : CalendarTeamName.regularSize,
              )
            else
              CalendarScoreline(
                homeName: homeName,
                awayName: awayName,
                ownIsHome: ownIsHome,
                homeScore: homeScore,
                awayScore: awayScore,
                finished: hasScores,
                nameSize:
                    compact ? compactNameSize : CalendarTeamName.regularSize,
                crestSize: compact
                    ? compactCrestSize
                    : CalendarScoreline.regularCrestSize + 10,
                limitNameLines: !compact,
              ),
            if (showMotmAction) ...[
              SizedBox(height: compact ? 2 : 14),
              InkWell(
                onTap: onMotmTap,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: EdgeInsets.symmetric(vertical: compact ? 0 : 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          cleanMotmAction,
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppTheme.accent,
                                    fontWeight: FontWeight.w400,
                                  ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_outlined,
                        size: 18,
                        color: AppTheme.accent,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
        footer: cleanAddress != null && cleanAddress.isNotEmpty
            ? CalendarAddressLine(
                cleanAddress,
                onTap: () => showMatchAddressSheet(context, cleanAddress),
                limitLines: !compact,
              )
            : null,
      ),
    );
  }
}

/// La fenêtre du match dans le nouveau design : quand, qui, où. Sa couleur
/// suit le type de match. Rien n'est coupé ni rétréci : elle grandit.
class _FenetreNuit extends StatelessWidget {
  const _FenetreNuit({required this.card, required this.adresse, this.vote});

  final MatchDetailHeaderCard card;
  final String adresse;
  final String? vote;

  (Color, Color, Color) get _couleurs => switch (card.matchType) {
        'amical' => const (
            Color(0xFF1B4F7C),
            Color(0xFF27699F),
            Color(0xFF123A5E)
          ),
        'entre_nous' => const (
            Color(0xFF2A1B57),
            Color(0xFF4A3292),
            Color(0xFF1B103C)
          ),
        null when card.unknownTypeAsFinished => (
            NuitTeinte.ardoise.fond,
            NuitTeinte.ardoise.bandeau,
            NuitCouleurs.sol
          ),
        _ => (
            NuitTeinte.marine.fond,
            NuitTeinte.marine.bandeau,
            const Color(0xFF091640)
          ),
      };

  @override
  Widget build(BuildContext context) {
    final (fond, bandeau, pied) = _couleurs;
    final jour = card.kickoffAt.toClub();
    final score =
        card.finished && card.homeScore != null && card.awayScore != null;
    final entreNous = card._isInternal && !score;
    final court = AppFormats.weekdayLong(card.kickoffAt);
    final semaine = '${court[0].toUpperCase()}${court.substring(1)}';
    final heure = AppFormats.time(card.kickoffAt);
    final type = card.typeLabel?.trim() ?? '';
    // En arrivant de l'accueil, c'est le passage qui peint les fonds.
    final enRoute = PorteeNuit.enRouteDe(context);
    return TraceNuit(
      PieceNuit.fenetre,
      child: MorceauNuit(
        PieceNuit.fenetre,
        couleur: fond,
        child: Material(
          color: enRoute ? Colors.transparent : fond,
          borderRadius: BorderRadius.circular(NuitMesures.rayonBulle),
          clipBehavior: enRoute ? Clip.none : Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MorceauNuit(
                PieceNuit.bandeau,
                couleur: bandeau,
                child: Container(
                  color: enRoute ? Colors.transparent : bandeau,
                  padding: const EdgeInsets.fromLTRB(14, 7, 14, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: MotsNuit(
                              {0: semaine, 1: nuitJourDeMatch(jour)},
                              child: Text(
                                '$semaine ${nuitJourEnMots(jour, annee: true)}',
                                style: NuitTexte.grand.enFort,
                              ),
                            ),
                          ),
                          if (card.showTime) ...[
                            const SizedBox(width: 12),
                            MotsNuit(
                              {2: heure},
                              child: Text(heure, style: NuitTexte.grand.enFort),
                            ),
                          ],
                        ],
                      ),
                      // Un match entre nous l'annonce déjà au centre.
                      if (!entreNous && type.isNotEmpty)
                        MorceauNuit(
                          PieceNuit.type,
                          child: Text(
                            type,
                            style: NuitTexte.petit.copyWith(
                              color: const Color(0xFFDBE4F5),
                              height: 18 / 15,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              MorceauNuit(
                PieceNuit.equipes,
                child: Container(
                  constraints: const BoxConstraints(minHeight: 62),
                  alignment: Alignment.center,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: entreNous
                      ? MorceauNuit(
                          PieceNuit.equipe,
                          rang: 2,
                          child: Text(
                            'Match entre nous',
                            textAlign: TextAlign.center,
                            style: NuitTexte.texte.enDemi,
                          ),
                        )
                      : _qui(context, score),
                ),
              ),
              if (vote != null) MorceauNuit(PieceNuit.vote, child: _vote()),
              if (adresse.isNotEmpty)
                _Ou(
                  adresse: adresse,
                  fond: pied,
                  onTap: () => _adresseNuit(context, adresse),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qui(BuildContext context, bool score) {
    final Widget milieu;
    if (score) {
      final nous = card.ownIsHome ? card.homeScore! : card.awayScore!;
      final eux = card.ownIsHome ? card.awayScore! : card.homeScore!;
      final couleur = nous > eux
          ? NuitCouleurs.gagne
          : nous == eux
              ? NuitCouleurs.nul
              : NuitCouleurs.perdu;
      final style =
          NuitTexte.score.enChiffres.copyWith(color: couleur, height: 48 / 44);
      milieu = Semantics(
        label: '${card.homeScore} – ${card.awayScore}',
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            for (final (rang, (signe, style)) in [
              ('${card.homeScore}', style),
              ('–', NuitTexte.grand.enFort.copyWith(color: couleur)),
              ('${card.awayScore}', style),
            ].indexed)
              MorceauNuit(
                PieceNuit.score,
                rang: rang,
                child: Text(signe, style: style),
              ),
          ],
        ),
      );
    } else {
      milieu = MorceauNuit(
        PieceNuit.equipe,
        rang: 2,
        child: Text('VS', style: NuitTexte.petit.enGris),
      );
    }
    // Texte très agrandi : l'un sous l'autre plutôt que des mots coupés.
    final empile = MediaQuery.textScalerOf(context).scale(1) > 1.35 &&
        MediaQuery.sizeOf(context).width < 500;
    final gauche = MorceauNuit(
      PieceNuit.equipe,
      child: _Cote(
        card.homeName,
        ecusson: card.ownIsHome,
        serre: score,
      ),
    );
    final droite = MorceauNuit(
      PieceNuit.equipe,
      rang: 1,
      child: _Cote(
        card.awayName,
        ecusson: !card.ownIsHome,
        droite: true,
        serre: score,
      ),
    );
    if (empile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [gauche, Center(child: milieu), droite],
      );
    }
    final ecart = SizedBox(width: score ? 8 : 12);
    return Row(
      children: [
        Expanded(child: gauche),
        ecart,
        milieu,
        ecart,
        Expanded(child: droite),
      ],
    );
  }

  Widget _vote() {
    final fait = vote!.startsWith('Vote enregistré');
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: fait
          ? Semantics(
              container: true,
              button: true,
              child: NuitAppui(
                onTap: card.onMotmTap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: 7,
                    children: [
                      const Icon(
                        NuitIcones.check,
                        size: 22,
                        color: NuitCouleurs.gagne,
                      ),
                      Flexible(child: Text(vote!, style: NuitTexte.texte)),
                      const Icon(
                        NuitIcones.suiv,
                        size: 22,
                        color: NuitCouleurs.gris,
                      ),
                    ],
                  ),
                ),
              ),
            )
          : NuitBouton.rouge(vote!, onTap: card.onMotmTap),
    );
  }
}

/// Une équipe : son nom entier, et l'écusson pour la nôtre.
class _Cote extends StatelessWidget {
  const _Cote(
    this.nom, {
    required this.ecusson,
    this.droite = false,
    this.serre = false,
  });

  final String nom;
  final bool ecusson;
  final bool droite;
  final bool serre;

  @override
  Widget build(BuildContext context) {
    final style = NuitTexte.texte.enDemi;
    final echelle = MediaQuery.textScalerOf(context);
    double largeur(String ligne) {
      final p = TextPainter(
        text: TextSpan(text: ligne, style: style),
        textDirection: TextDirection.ltr,
        textScaler: echelle,
        maxLines: 1,
      )..layout();
      final w = p.width + 1;
      p.dispose();
      return w;
    }

    final texte = Flexible(
      child: LayoutBuilder(
        builder: (context, c) => Text(
          CalendarTeamName.balancedLines(
            nom,
            largeur,
            c.maxWidth,
            lineLimit: 6,
          ).join('\n'),
          semanticsLabel: nom,
          textAlign: droite ? TextAlign.right : TextAlign.left,
          textWidthBasis: TextWidthBasis.longestLine,
          style: style,
        ),
      ),
    );
    if (!ecusson || !ClubRules.showCrestInFixtures) {
      return Row(
        mainAxisAlignment:
            droite ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [texte],
      );
    }
    final blason = ExcludeSemantics(
      child: Image(
        image: ClubIdentity.crestImage,
        width: 28,
        height: 34,
        fit: BoxFit.contain,
      ),
    );
    return Row(
      mainAxisAlignment:
          droite ? MainAxisAlignment.end : MainAxisAlignment.start,
      spacing: serre ? 7 : 9,
      children: droite ? [texte, blason] : [blason, texte],
    );
  }
}

/// L'adresse : un bouton sur toute la largeur, avec une épingle et une flèche.
class _Ou extends StatelessWidget {
  const _Ou({required this.adresse, required this.fond, required this.onTap});

  final String adresse;
  final Color fond;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MorceauNuit(
        PieceNuit.pied,
        couleur: fond,
        child: Semantics(
          container: true,
          button: true,
          hint: 'Ouvrir l’adresse',
          child: Material(
            color: PorteeNuit.enRouteDe(context) ? Colors.transparent : fond,
            child: InkWell(
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 9, 9, 9),
                  child: Row(
                    spacing: 8,
                    children: [
                      const MorceauNuit(
                        PieceNuit.epingle,
                        child: Icon(
                          NuitIcones.locationOn,
                          size: 22,
                          color: NuitCouleurs.encre,
                        ),
                      ),
                      Expanded(
                        child: MorceauNuit(
                          PieceNuit.adresse,
                          child: Text(adresse, style: NuitTexte.texte),
                        ),
                      ),
                      const MorceauNuit(
                        PieceNuit.fleche,
                        child: Icon(
                          NuitIcones.suiv,
                          size: 22,
                          color: NuitCouleurs.gris,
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

Future<void> _adresseNuit(BuildContext context, String adresse) async {
  final geste = await nuitFeuille<String>(
    context,
    titre: 'Adresse du match',
    texte: adresse,
    contenu: (context) => Column(
      spacing: 10,
      children: [
        NuitBouton.rouge(
          'Choisir le GPS',
          icone: NuitIcones.itineraire,
          onTap: () => Navigator.pop(context, 'gps'),
        ),
        NuitBouton.noir(
          'Copier l’adresse',
          onTap: () => Navigator.pop(context, 'copie'),
        ),
        NuitBouton.noir(
          'Partager',
          icone: NuitIcones.partager,
          onTap: () => Navigator.pop(context, 'partage'),
        ),
      ],
    ),
  );
  if (geste == null || !context.mounted) return;
  switch (geste) {
    case 'copie':
      await copyLinkOrShow(
        context,
        link: adresse,
        title: 'Adresse',
        copiedMessage: 'Adresse copiée.',
      );
    case 'partage':
      await Share.share(adresse);
    default:
      final appli = await nuitFeuille<MatchGpsApp>(
        context,
        titre: 'Choisir le GPS',
        contenu: (context) => NuitLignesFeuille([
          for (final a in matchGpsAppsForPlatform(defaultTargetPlatform))
            NuitLigne(
              nom: switch (a) {
                MatchGpsApp.plans => 'Plans',
                MatchGpsApp.googleMaps => 'Google Maps',
                MatchGpsApp.waze => 'Waze',
              },
              onTap: () => Navigator.pop(context, a),
            ),
        ]),
      );
      if (appli == null || !context.mounted) return;
      final ok = await launchUrl(
        matchGpsUri(appli, adresse),
        mode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
        webOnlyWindowName: kIsWeb ? '_self' : null,
      );
      if (!ok && context.mounted) {
        nuitMot(context, 'Impossible d’ouvrir la carte.');
      }
  }
}
