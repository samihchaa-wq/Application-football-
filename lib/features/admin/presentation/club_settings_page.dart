import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/features/admin/presentation/expired_invite_notice.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'club_settings_nuit.dart';

/// Réglages du club, réservés à ses administrateurs : nom, invitation des
/// joueurs, fonctionnalités à activer ou non.
class ClubSettingsPage extends ConsumerStatefulWidget {
  const ClubSettingsPage({super.key, this.openSection});

  /// Rubrique ouverte à l'arrivée (clé de [_ClubSettingsPageState._sectionTitles]),
  /// quand un autre écran envoie ici pour un réglage précis.
  final String? openSection;

  @override
  ConsumerState<ClubSettingsPage> createState() => _ClubSettingsPageState();
}

class _ClubSettingsPageState extends ConsumerState<ClubSettingsPage> {
  final _nameController = TextEditingController();
  final _shortNameController = TextEditingController();
  final _homeAddressController = TextEditingController();
  final _contactNameController = TextEditingController();
  final _contactEmailController = TextEditingController();
  final _contactPhoneController = TextEditingController();
  final _postalAddressController = TextEditingController();
  final _websiteController = TextEditingController();
  final _registrationNumberController = TextEditingController();

  Club? _club;
  ClubModules _modules = const ClubModules.allEnabled();
  List<ClubRule> _rules = const [];
  int _usualSquadSize = 14;
  final Set<String> _pendingRules = {};
  bool _loading = true;

  bool _savingHomeAddress = false;
  bool _savingUsualSquadSize = false;
  bool _renewingCode = false;

  final Set<ClubModule> _pendingModules = {};

  /// Les personnes choisies pour piloter le live.
  String? _nomsPilotes;

  /// Un réglage part parfois après la fermeture de la page : il s'enregistre
  /// quand même.
  late final ProviderContainer _boite =
      ProviderScope.containerOf(context, listen: false);

  void _redessine(VoidCallback change) => setState(change);

  /// Dernière valeur enregistrée de chaque champ : sert à prévenir la
  /// personne avant de quitter avec une saisie non enregistrée.
  final Map<TextEditingController, String> _saved = {};

  void _setSaved(TextEditingController controller, String text) {
    controller.text = text;
    _saved[controller] = text.trim();
  }

  bool _hasUnsavedChanges() {
    for (final controller in [
      _nameController,
      _shortNameController,
      _homeAddressController,
      _contactNameController,
      _contactEmailController,
      _contactPhoneController,
      _postalAddressController,
      _websiteController,
      _registrationNumberController,
    ]) {
      if (controller.text.trim() != (_saved[controller] ?? '')) return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    _boite;
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _shortNameController.dispose();
    _homeAddressController.dispose();
    _contactNameController.dispose();
    _contactEmailController.dispose();
    _contactPhoneController.dispose();
    _postalAddressController.dispose();
    _websiteController.dispose();
    _registrationNumberController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
    });
    try {
      final repository = ref.read(clubRepositoryProvider);
      final club = await repository.fetchMyClub();
      final modules = await repository.fetchModules();
      final rules = await repository.fetchRules();
      final homeAddress = await repository.fetchHomeAddress();
      final usualSquadSize = await repository.fetchUsualSquadSize();
      final contact = await repository.fetchContact();
      if (!mounted) return;
      _fillContact(contact);
      setState(() {
        _club = club;
        _modules = modules;
        _rules = rules;
        _setSaved(_nameController, club.name);
        _setSaved(_shortNameController, club.shortName);
        _setSaved(_homeAddressController, homeAddress ?? '');
        _usualSquadSize = usualSquadSize;
        _loading = false;
      });
      _lisPilotes();
      if (widget.openSection == 'contact') _ouvreCoordonnees();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _saveHomeAddress({bool quiet = false}) async {
    final address = _homeAddressController.text.trim();
    if (address.length > 200 || address.contains(RegExp(r'[\r\n\t]'))) {
      _showMessage(
        'L’adresse doit tenir sur une ligne (200 caractères maximum).',
      );
      return false;
    }
    setState(() => _savingHomeAddress = true);
    try {
      final saved = await ref
          .read(clubRepositoryProvider)
          .updateHomeAddress(address.isEmpty ? null : address);
      if (!mounted) return false;
      _setSaved(_homeAddressController, saved ?? '');
      if (!quiet) {
        _showMessage(
          saved == null
              ? 'Adresse du terrain effacée.'
              : 'Adresse du terrain enregistrée.',
        );
      }
      return true;
    } catch (_) {
      if (mounted) {
        _showMessage('L’adresse du terrain n’a pas pu être enregistrée.');
      }
      return false;
    } finally {
      if (mounted) setState(() => _savingHomeAddress = false);
    }
  }

  List<TextEditingController> get _contactControllers => [
        _contactNameController,
        _contactEmailController,
        _contactPhoneController,
        _postalAddressController,
        _websiteController,
        _registrationNumberController,
      ];

  bool _contactDirty() =>
      _contactControllers.any((c) => c.text.trim() != (_saved[c] ?? ''));

  void _fillContact(ClubContact contact) {
    _setSaved(_contactNameController, contact.contactName ?? '');
    _setSaved(_contactEmailController, contact.email ?? '');
    _setSaved(_contactPhoneController, contact.phone ?? '');
    _setSaved(_postalAddressController, contact.postalAddress ?? '');
    _setSaved(_websiteController, contact.website ?? '');
    _setSaved(_registrationNumberController, contact.registrationNumber ?? '');
  }

  static String? _clean(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  /// Premier problème de saisie trouvé, ou null si tout est correct. Le
  /// serveur refait les mêmes contrôles.
  String? _contactProblem(ClubContact contact) =>
      _contactProblems(contact).values.firstOrNull;

  /// Le problème de chaque champ mal rempli, dans l'ordre de la page.
  Map<TextEditingController, String> _contactProblems(ClubContact contact) {
    final problems = <TextEditingController, String>{};
    final email = contact.email;
    if (email != null &&
        !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
      problems[_contactEmailController] =
          'L’adresse e-mail du club n’est pas valide.';
    }
    final phone = contact.phone;
    if (phone != null &&
        !RegExp(r'^\+?[0-9][0-9 .()-]{5,24}$').hasMatch(phone)) {
      problems[_contactPhoneController] =
          'Le numéro de téléphone n’est pas valide.';
    }
    final address = contact.postalAddress;
    if (address != null && (address.length < 5 || address.length > 300)) {
      problems[_postalAddressController] =
          'L’adresse postale doit compter entre 5 et 300 caractères.';
    }
    final website = contact.website;
    if (website != null && (website.length > 200 || website.contains(' '))) {
      problems[_websiteController] = 'L’adresse du site n’est pas valide.';
    }
    final number = contact.registrationNumber?.replaceAll(' ', '');
    if (number != null &&
        !RegExp(r'^(W[0-9]{9}|[0-9]{9}|[0-9]{14})$')
            .hasMatch(number.toUpperCase())) {
      problems[_registrationNumberController] =
          'Numéro attendu : RNA (W + 9 chiffres), SIREN (9 chiffres) '
          'ou SIRET (14 chiffres).';
    }
    return problems;
  }

  ClubContact _contactSaisi() => ClubContact(
        contactName: _clean(_contactNameController),
        email: _clean(_contactEmailController),
        phone: _clean(_contactPhoneController),
        postalAddress: _clean(_postalAddressController),
        website: _clean(_websiteController),
        registrationNumber: _clean(_registrationNumberController),
      );

  Future<bool> _saveContact({bool quiet = false}) async {
    final contact = _contactSaisi();
    final problem = _contactProblem(contact);
    if (problem != null) {
      _showMessage(problem);
      return false;
    }
    try {
      final saved =
          await ref.read(clubRepositoryProvider).updateContact(contact);
      if (!mounted) return false;
      _fillContact(saved);
      // L'adresse postale débloque les factures qui l'attendaient.
      ref
        ..invalidate(clubSubscriptionProvider)
        ..invalidate(clubInvoicesProvider)
        ..invalidate(clubCreditNotesProvider);
      if (!quiet) _showMessage('Coordonnées du club enregistrées.');
      return true;
    } catch (_) {
      if (mounted) {
        _showMessage('Les coordonnées n’ont pas pu être enregistrées.');
      }
      return false;
    } finally {
      if (mounted) setState(() {});
    }
  }

  Future<void> _saveUsualSquadSize(int value) async {
    if (_savingUsualSquadSize || value < 1 || value > 30) return;
    if (mounted) setState(() => _savingUsualSquadSize = true);
    try {
      final saved =
          await _boite.read(clubRepositoryProvider).updateUsualSquadSize(value);
      if (mounted) setState(() => _usualSquadSize = saved);
      // Les formulaires de futurs matchs relisent le quota du club.
      _boite.invalidate(featureFlagsControllerProvider);
    } catch (_) {
      if (mounted) {
        _showMessage('Le nombre de convoqués n’a pas pu être enregistré.');
      }
    } finally {
      if (mounted) setState(() => _savingUsualSquadSize = false);
    }
  }

  Future<void> _copyInviteLink() async {
    final club = _club;
    if (club == null) return;
    if (club.inviteCodeIsExpired()) {
      await showExpiredInviteNotice(context);
      return;
    }
    await copyLinkOrShow(
      context,
      link: club.inviteLink,
      title: 'Lien d’inscription',
      copiedMessage: 'Lien d’inscription copié — partage-le à tes joueurs.',
    );
  }

  Future<void> _renewInviteCode() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        scrollable: true,
        title: const Text('Changer le code d’invitation\u00A0?'),
        content: const Text(
          'L’ancien code et l’ancien lien ne fonctionneront plus. Les joueurs '
          'déjà inscrits ne sont pas concernés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Changer le code'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _renewingCode = true);
    try {
      final code =
          await ref.read(clubRepositoryProvider).regenerateInviteCode();
      if (!mounted) return;
      // La nouvelle date de fin est celle que la base vient d'enregistrer ;
      // si on ne peut pas la relire, on affiche la durée annoncée (30 jours).
      DateTime expiresAt = ServerClock.now().add(inviteCodeValidity);
      try {
        final fresh = await ref.read(clubRepositoryProvider).fetchMyClub();
        expiresAt = fresh.inviteCodeExpiresAt ?? expiresAt;
      } catch (_) {}
      if (!mounted) return;
      final club = _club;
      if (club != null) {
        setState(() {
          _club = Club(
            id: club.id,
            name: club.name,
            shortName: club.shortName,
            inviteCode: code,
            inviteCodeExpiresAt: expiresAt,
            primaryColor: club.primaryColor,
            secondaryColor: club.secondaryColor,
            logoPath: club.logoPath,
          );
        });
      }
      refreshClubConfiguration(ref.invalidate);
      _showMessage('Nouveau code d’invitation : $code');
    } catch (_) {
      if (mounted) _showMessage('Le code n’a pas pu être changé.');
    } finally {
      if (mounted) setState(() => _renewingCode = false);
    }
  }

  Future<void> _setModule(ClubModule module, bool enabled) async {
    setState(() => _pendingModules.add(module));
    try {
      final modules = await ref
          .read(clubRepositoryProvider)
          .setModule(module, enabled: enabled);
      if (!mounted) return;
      setState(() => _modules = modules);
      // Les écrans qui dépendent de ce réglage se mettent à jour.
      refreshClubConfiguration(ref.invalidate);
    } catch (_) {
      if (mounted) _showMessage('Le réglage n’a pas pu être enregistré.');
    } finally {
      if (mounted) setState(() => _pendingModules.remove(module));
    }
  }

  Future<void> _setRule(ClubRule rule, int? value) async {
    if (mounted) setState(() => _pendingRules.add(rule.key));
    try {
      final rules =
          await _boite.read(clubRepositoryProvider).setRule(rule.key, value);
      if (mounted) setState(() => _rules = rules);
      applyClubRules(rules);
      refreshClubConfiguration(_boite.invalidate);
    } catch (_) {
      if (mounted) _showMessage('La règle n’a pas pu être enregistrée.');
    } finally {
      if (mounted) setState(() => _pendingRules.remove(rule.key));
    }
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      hasChanges: _hasUnsavedChanges,
      confirm: confirmDiscardEdits,
      child: _nuit(),
    );
  }
}

/// Durée de validité d'un code d'invitation renouvelé (règle de la base).
const Duration inviteCodeValidity = Duration(days: 30);
