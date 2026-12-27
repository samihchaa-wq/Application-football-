import 'package:petit_filet/features/auth/presentation/legal_document_page.dart';
import 'package:petit_filet/features/legal/domain/legal_documents.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petit_filet/features/legal/data/offer_terms_provider.dart';
import 'package:petit_filet/features/legal/domain/offer_terms.dart';

void main() {
  test('les cinq textes légaux existent, chacun à sa propre adresse', () {
    expect(
      legalDocuments.map((document) => document.slug),
      ['mentions', 'cgu', 'confidentialite', 'cgv', 'donnees-club'],
    );
    for (final document in legalDocuments) {
      expect(document.sections, isNotEmpty);
      expect(legalDocumentBySlug(document.slug), same(document));
    }
    expect(legalDocumentBySlug('inconnu'), isNull);
  });

  test('la version des textes suit le format attendu par le serveur', () {
    expect(RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(legalVersion), isTrue);
    expect(
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(clubContractVersion),
      isTrue,
    );
  });

  test('l’accord sur les données couvre l’article 28 du RGPD', () {
    final text = clubDataProcessingAgreement.sections
        .expand((section) => [section.title, ...section.paragraphs])
        .join(' ')
        .toLowerCase();
    for (final topic in [
      'sous-traitant',
      'instructions',
      'confidentialité',
      'sécurité',
      'violation',
      'supprimer',
      'audit',
      'sous-traitants',
    ]) {
      expect(text, contains(topic), reason: topic);
    }
  });

  test('la date de version s’écrit à la française', () {
    expect(legalVersionDate('2026-12-13'), '13/12/2026');
  });

  test('les textes destinés aux clubs affichent la version du contrat', () {
    expect(legalVersionOf(clubSalesTerms), clubContractVersion);
    expect(legalVersionOf(clubDataProcessingAgreement), clubContractVersion);
    expect(legalVersionOf(termsOfUse), legalVersion);
  });

  test('la politique de confidentialité couvre les points obligatoires', () {
    final text = privacyPolicy.sections
        .expand((section) => [section.title, ...section.paragraphs])
        .join(' ')
        .toLowerCase();
    for (final topic in [
      'responsable',
      'combien de temps',
      'cnil',
      'moins de 15 ans',
      'supprimer ton compte',
      'télécharger tes données',
    ]) {
      expect(text, contains(topic), reason: topic);
    }
  });

  test('la politique dit ce que l’appli garde des visites et de l’avatar', () {
    String paragraphe(String debut) => privacyPolicy.sections
        .expand((section) => section.paragraphs)
        .firstWhere((texte) => texte.startsWith(debut), orElse: () => '');

    // Les jours comptés depuis novembre 2026, puis montrés par des badges.
    expect(
      paragraphe('• Jours d’ouverture'),
      allOf(contains('Ni l’heure'), contains('ni ce que tu y fais')),
    );
    expect(paragraphe('• Compter les jours'), contains('intérêt légitime'));
    // Le dessin choisi dit quelque chose de la personne : il est annoncé.
    expect(paragraphe('• Compte :'), contains('avatar si tu le personnalises'));
    final suppression = paragraphe('Quand ton compte est supprimé');
    expect(suppression, contains('avatar'));
    expect(suppression, contains('jours d’ouverture'));
    // Un nouveau texte se fait accepter de nouveau.
    expect(legalVersion.compareTo('2026-12-11'), greaterThan(0));
  });

  testWidgets('la page affiche le document demandé', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offerTermsProvider.overrideWith((ref) async => const OfferTerms()),
        ],
        child: const MaterialApp(home: LegalDocumentPage(slug: 'cgu')),
      ),
    );
    expect(find.text('Conditions générales d’utilisation'), findsOneWidget);
    expect(find.text('1. Objet'), findsOneWidget);
  });

  testWidgets('une adresse inconnue ne plante pas', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          offerTermsProvider.overrideWith((ref) async => const OfferTerms()),
        ],
        child: const MaterialApp(home: LegalDocumentPage(slug: 'rien')),
      ),
    );
    expect(find.text('Ce document n’existe pas.'), findsOneWidget);
  });
}
