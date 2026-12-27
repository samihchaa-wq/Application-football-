// La feuille d'un match joué, pour les essais des vraies pages : onze joueurs,
// quatre remplaçants, trois buts à un.
import 'dart:ui' show Offset;

import 'package:petit_filet/features/sports_management/domain/football_formation.dart';

const _onze = 'GB:Yanis|DG:Margaux|DCG:Samba|DCD:Pierre-Emmanuel|DD:Thomas Ra.|'
    'MDG:Aurélien|MDD:Baptiste|MOC:Tiago|AG:Gaël|BU:Corentin|AD:Rayan';
const _banc = ['Driss', 'Thomas Pe.', 'Nassim', 'Hugo'];

/// La composition de [match], telle que l'envoie le serveur. [finie] : avec les
/// buts et les passes. [hdm] porte la couronne.
Map<String, dynamic> compoDuMatch(
  String match, {
  bool finie = false,
  String? hdm,
}) {
  final places = formationForCode('4-2-1-3').slots;
  Map<String, dynamic> joueur(String nom, String zone, int i, Offset? ou) => {
        'participant_id': nom,
        'season_player_id': 'sp-$nom',
        'display_name': nom,
        'is_goalkeeper': nom == 'Yanis',
        'zone': zone,
        'x': ou?.dx,
        'y': ou?.dy,
        'sort_order': i,
        if (finie) ...{
          'goals': nom == 'Corentin'
              ? 2
              : nom == 'Hugo'
                  ? 1
                  : 0,
          'assists': nom == 'Tiago' ? 1 : 0,
          'is_motm': nom == hdm,
        } else ...{
          'availability_status': 'available',
          'convocation_status': 'convoked',
          'selection_status': zone == 'field' ? 'starter' : 'substitute',
        },
      };
  return {
    'match_id': match,
    'formation_code': '4-2-1-3',
    'status': 'published',
    'version': 1,
    'entries': [
      for (final (i, p) in _onze.split('|').indexed)
        joueur(
          p.split(':')[1],
          'field',
          i,
          places.firstWhere((s) => s.label == p.split(':')[0]).position,
        ),
      for (final (i, n) in _banc.indexed) joueur(n, 'bench', i, null),
    ],
  };
}

Map<String, dynamic> _but(int minute, {String? de, String? passe}) => {
      'id': 'b$minute',
      'minute': minute,
      'team_side': de == null ? 'opponent' : 'as_grinta',
      'scorer_participant_id': de,
      'scorer_name': de,
      'assist_participant_id': passe,
      'assist_name': passe,
      'assist_kind': passe == null ? 'none' : 'player',
      'source': 'live',
    };

final butsDuMatch = [
  _but(8, de: 'Corentin', passe: 'Tiago'),
  _but(19),
  _but(31, de: 'Corentin'),
  _but(74, de: 'Hugo'),
];
