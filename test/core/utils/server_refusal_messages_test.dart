import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  String message(String code, String text) =>
      humanizeError(PostgrestException(message: text, code: code));

  test('voter depuis un second appareil dit que le vote est déjà enregistré',
      () {
    expect(
      message('23505', 'MOTM vote is immutable and has already been cast'),
      'Ton vote est déjà enregistré.',
    );
  });

  test('supprimer une équipe qui a des matchs dit pourquoi', () {
    expect(
      message(
        '23503',
        'Opponent is used by match history and cannot be deleted',
      ),
      'Cette équipe a déjà des matchs : elle ne peut pas être supprimée.',
    );
  });

  test('supprimer un joueur qui a des matchs nomme le vrai bouton', () {
    expect(
      message(
        '23503',
        'Ce joueur a déjà des matchs ou des statistiques : il ne peut pas être '
            'supprimé. Utilise « Archiver » pour le sortir de l’effectif sans '
            'rien effacer.',
      ),
      'Ce joueur a déjà des matchs ou des statistiques : il ne peut pas être '
      'supprimé. Utilise « Retirer de l’effectif » pour le mettre de côté sans '
      'rien effacer.',
    );
  });

  test('un serveur surchargé se dit, au lieu d’une erreur sans explication',
      () {
    const lent = 'Le serveur met trop de temps à répondre. Réessaie.';
    expect(
      message('57014', 'canceling statement due to statement timeout'),
      lent,
    );
    expect(
      message(
        'PGRST003',
        'Timed out acquiring connection from connection pool.',
      ),
      lent,
    );
  });

  test('les autres doublons gardent leur message', () {
    expect(
      message(
        '23505',
        'duplicate key value violates unique constraint "x_key"',
      ),
      'Cet élément existe déjà.',
    );
    expect(
      message('23503', 'update or delete on table "x" violates foreign key'),
      'Action impossible : cet élément est encore utilisé ailleurs.',
    );
  });
}
