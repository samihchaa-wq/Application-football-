import 'dart:typed_data';

import 'package:petit_filet/features/badges/presentation/badge_descriptor.dart';
import 'package:petit_filet/features/badges/presentation/badge_emblem_body.dart';
import 'package:petit_filet/features/badges/presentation/starry_badge_background.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/core/nuit/nouveau_design.dart';

export 'package:petit_filet/features/badges/presentation/badge_descriptor.dart';

const Color kDefaultBadgeColor = Color(0xFF3A4568);

/// Largeur maximale gardée en mémoire pour une illustration : les emblèmes
/// culminent à environ 123 points, 360 pixels couvrent les écrans les plus
/// denses.
const int _maxDecodedWidth = 360;

/// Largeur minimale : la moitié de l'image enregistrée (400 pixels). Sur le
/// web, Flutter la réduit au décodage sans la lisser ; au-delà de deux fois,
/// les petits badges sortaient en escalier.
const int _minDecodedWidth = 200;

Color? parseBadgeColor(String? hex) {
  if (hex == null) return null;
  var value = hex.trim().replaceAll('#', '');
  if (value.length == 6) value = 'FF$value';
  if (value.length != 8) return null;
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? null : Color(parsed);
}

/// Emoji tel qu'il s'affiche sur un badge.
///
/// L'icône calendrier (📅, 📆) est dessinée avec une date en anglais
/// (« JULY 17 ») par la plupart des téléphones : elle est remplacée par le
/// calendrier à spirale, sans texte. Les badges déjà créés gardent leur
/// emoji en base ; seul l'affichage change.
String displayBadgeEmoji(String emoji) => switch (emoji.trim()) {
      '📅' || '📆' => '🗓️',
      _ => emoji,
    };

String? baremeLabelFor(String? metric, int? value) {
  if (metric == null || value == null) return null;
  if (metric == 'max_match_goals' ||
      metric == 'max_match_assists' ||
      metric == 'seasons_complete' ||
      metric == 'bet_against_grinta' ||
      metric.startsWith('title_')) {
    return null;
  }
  return '$value';
}

/// Emblème d'un badge : un rectangle unique empilant l'illustration, la valeur
/// atteinte, le critère mesuré et sa temporalité.
class BadgeEmblem extends StatelessWidget {
  const BadgeEmblem({
    super.key,
    required this.emoji,
    required this.size,
    this.imageUrl,
    this.imageBytes,
    this.color,
    this.baremeLabel,
    this.descriptor,
    this.showStar = false,
    this.starCount = 1,
  });

  final String emoji;
  final double size;
  final String? imageUrl;

  /// Image locale déjà préparée, utilisée notamment pour l'aperçu avant
  /// création. Elle est prioritaire sur [imageUrl].
  final Uint8List? imageBytes;
  final String? color;
  final String? baremeLabel;

  /// Le socle. À défaut, une mention générique déduite de la nature du badge.
  final BadgeDescriptor? descriptor;

  final bool showStar;
  final int starCount;

  BadgeDescriptor get _descriptor {
    final given = descriptor;
    if (given != null) return given;
    if (showStar) return const BadgeDescriptor('PALMARÈS');
    if (baremeLabel != null) return const BadgeDescriptor('PERFORMANCE');
    return const BadgeDescriptor('EXPLOIT');
  }

  @override
  Widget build(BuildContext context) {
    final base = parseBadgeColor(color) ?? kDefaultBadgeColor;
    final fallback = Text(
      displayBadgeEmoji(emoji),
      style: TextStyle(fontSize: size * 0.49),
    );
    final sourceUrl = imageUrl?.trim();
    final localBytes = imageBytes;
    final decodedWidth = (size * MediaQuery.devicePixelRatioOf(context))
        .ceil()
        .clamp(_minDecodedWidth, _maxDecodedWidth)
        .toInt();
    final illustration = localBytes != null && localBytes.isNotEmpty
        ? Image.memory(
            localBytes,
            width: double.infinity,
            height: double.infinity,
            fit: BoxFit.cover,
            cacheWidth: decodedWidth,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => fallback,
          )
        : sourceUrl == null || sourceUrl.isEmpty
            ? fallback
            // L'image est demandée telle qu'enregistrée (environ 30 Ko), pas
            // redimensionnée par Supabase : voir profile_photo_urls.dart.
            : Image.network(
                sourceUrl,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
                cacheWidth: decodedWidth,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, __, ___) => fallback,
              );

    // Badge du Ballon d'or : même format que les autres, seul le fond change.
    // L'image se place comme sur les autres badges, devant le ciel étoilé.
    final starry = isBallonDorBadgeColor(color);
    final hasImage = (localBytes != null && localBytes.isNotEmpty) ||
        (sourceUrl != null && sourceUrl.isNotEmpty);
    // Le nouveau design change l'écriture des écrans, pas celle des badges.
    final body = DefaultTextStyle.merge(
      style: TextStyle(fontFamily: NouveauDesign.actif ? 'Roboto' : null),
      child: BadgeEmblemBody(
        size: size,
        base: base,
        descriptor: _descriptor,
        value: baremeLabel,
        child: starry
            ? Stack(
                fit: StackFit.expand,
                children: [
                  const StarryBadgeBackground(),
                  if (hasImage)
                    illustration
                  else
                    Center(
                      child: Icon(
                        Icons.emoji_events,
                        color: const Color(0xFFFFD76A),
                        size: size * 0.4,
                      ),
                    ),
                ],
              )
            : illustration,
      ),
    );
    if (!showStar) return body;

    // Les étoiles chevauchent le bord haut : moitié au-dessus du rectangle,
    // moitié dedans. Le débord est réservé dans la hauteur du widget, il n'est
    // donc jamais rogné par la ligne qui l'accueille.
    final overhang = size * kBadgeEmblemStarOverhangRatio;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        Padding(padding: EdgeInsets.only(top: overhang), child: body),
        // Une rangée fournie se réduit plutôt que d'élargir l'emblème.
        SizedBox(
          width: size,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _StarRow(size: size, count: starCount),
          ),
        ),
      ],
    );
  }
}

/// Les étoiles de palmarès, alignées sur le haut de l'emblème.
class _StarRow extends StatelessWidget {
  const _StarRow({required this.size, required this.count});

  final double size;
  final int count;

  @override
  Widget build(BuildContext context) {
    final stars = count < 1 ? 1 : count;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < stars; i++)
          Icon(
            Icons.star_rounded,
            size: size * kBadgeEmblemStarRatio,
            color: const Color(0xFFFCC21B),
            shadows: [
              Shadow(
                color: const Color(0x8C000000),
                blurRadius: size * 0.03,
              ),
            ],
          ),
      ],
    );
  }
}
