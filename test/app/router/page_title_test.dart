import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/app/router/page_title.dart';

void main() {
  test('chaque page publique a son titre', () {
    expect(pageTitleForPath('/auth/sign-in'), 'Connexion · Petit Filet');
    expect(pageTitleForPath('/auth/register'), 'Inscription · Petit Filet');
    expect(
        pageTitleForPath('/legal/mentions'), 'Mentions légales · Petit Filet');
    expect(pageTitleForPath('/legal/confidentialite'),
        'Confidentialité · Petit Filet');
  });

  test('les pages du club ont un titre', () {
    expect(pageTitleForPath('/matches'), 'Calendrier · Petit Filet');
    expect(pageTitleForPath('/matches/42'), 'Match · Petit Filet');
    expect(pageTitleForPath('/matches/42/vote'), 'Vote · Petit Filet');
    expect(pageTitleForPath('/admin/waitlist'), 'Administration · Petit Filet');
  });

  test('adresse inconnue : le nom de l’appli seul', () {
    expect(pageTitleForPath('/'), 'Petit Filet');
    expect(pageTitleForPath('/zzz'), 'Petit Filet');
    expect(pageTitleForPath('/legal/inconnu'), 'Petit Filet');
  });
}
