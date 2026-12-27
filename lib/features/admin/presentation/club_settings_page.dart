import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/core/widgets/dispose_with.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/club/club_identity.dart';
import 'package:petit_filet/core/club/club_rules.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/core/utils/club_time.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/pf_switch_tile.dart';
import 'package:petit_filet/features/admin/presentation/club_number_field.dart';
import 'package:petit_filet/features/billing/data/invoice_repository.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/club/data/club_subscription.dart';
import 'package:petit_filet/features/players/data/roster_repository.dart';
import 'package:petit_filet/features/club/presentation/club_rules_sync.dart';
import 'package:petit_filet/features/feature_flags/presentation/feature_flags_controller.dart';
import 'package:petit_filet/features/season_wrapped/domain/wrapped_stat_selection.dart';
import 'package:flutter/material.dart';
import 'package:petit_filet/features/admin/presentation/expired_invite_notice.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/core/widgets/copy_link_or_show.dart';
import 'package:petit_filet/core/utils/server_clock.dart';
import 'package:image_picker/image_picker.dart';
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
  final _settingsSearchController = TextEditingController();
  String _settingsSearch = '';

  Club? _club;
  ClubModules _modules = const ClubModules.allEnabled();
  List<ClubRule> _rules = const [];
  int _usualSquadSize = 14;
  final Set<String> _pendingRules = {};
  Object? _loadError;
  bool _loading = true;
  bool _savingIdentity = false;
  bool _savingHomeAddress = false;
  bool _savingContact = false;
  bool _savingUsualSquadSize = false;
  bool _renewingCode = false;
  bool _savingLogo = false;

  final Set<ClubModule> _pendingModules = {};

  /// Nouveau design : les personnes choisies pour piloter le live.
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
    _settingsSearchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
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
      if (NouveauDesign.actif) {
        _lisPilotes();
        if (widget.openSection == 'contact') _ouvreCoordonnees();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = error;
        _loading = false;
      });
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _saveIdentity({bool quiet = false}) async {
    final name = _nameController.text.trim();
    final shortName = _shortNameController.text.trim();
    if (name.length < 2 || name.length > 80) {
      _showMessage('Le nom du club doit compter entre 2 et 80 caractères.');
      return false;
    }
    if (shortName.length < 2 || shortName.length > 12) {
      _showMessage('Le nom court doit compter entre 2 et 12 caractères.');
      return false;
    }

    setState(() => _savingIdentity = true);
    try {
      final club = await ref
          .read(clubRepositoryProvider)
          .updateIdentity(name: name, shortName: shortName);
      if (!mounted) return false;
      final previous = _club;
      _saved[_nameController] = name;
      _saved[_shortNameController] = shortName;
      setState(() {
        _club = Club(
          id: club.id,
          name: club.name,
          shortName: club.shortName,
          inviteCode: club.inviteCode,
          inviteCodeExpiresAt: previous?.inviteCodeExpiresAt,
          primaryColor: club.primaryColor ?? previous?.primaryColor,
          secondaryColor: club.secondaryColor ?? previous?.secondaryColor,
          logoPath: previous?.logoPath,
        );
      });
      refreshClubConfiguration(ref.invalidate);
      ClubIdentity.set(name: club.name, shortName: club.shortName);
      if (!quiet) _showMessage('Nom du club enregistré.');
      return true;
    } catch (_) {
      if (mounted) _showMessage('Le nom du club n’a pas pu être enregistré.');
      return false;
    } finally {
      if (mounted) setState(() => _savingIdentity = false);
    }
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

  bool _identityDirty() =>
      _nameController.text.trim() != (_saved[_nameController] ?? '') ||
      _shortNameController.text.trim() != (_saved[_shortNameController] ?? '');

  bool _addressDirty() =>
      _homeAddressController.text.trim() !=
      (_saved[_homeAddressController] ?? '');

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

  bool get _savingAny =>
      _savingIdentity || _savingHomeAddress || _savingContact;

  /// Un seul bouton pour tout ce qui est saisi à la main : on enregistre
  /// chaque groupe modifié, et on s'arrête au premier refus.
  Future<void> _saveAll() async {
    if (_savingAny) return;
    if (_identityDirty() && !await _saveIdentity(quiet: true)) return;
    if (!mounted) return;
    if (_addressDirty() && !await _saveHomeAddress(quiet: true)) return;
    if (!mounted) return;
    if (_contactDirty() && !await _saveContact(quiet: true)) return;
    if (mounted) _showMessage('Réglages enregistrés.');
  }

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
    setState(() => _savingContact = true);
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
      if (mounted) setState(() => _savingContact = false);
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

  void _adoptClub(Club club) {
    setState(() => _club = club);
    refreshClubConfiguration(ref.invalidate);
    ClubIdentity.setLogoUrl(ref.read(clubRepositoryProvider).logoUrl(club));
  }

  Future<void> _pickLogo() async {
    final club = _club;
    if (club == null || _savingLogo) return;
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    if (file == null || !mounted) return;
    setState(() => _savingLogo = true);
    try {
      final bytes = await file.readAsBytes();
      final name = file.name;
      final ext = name.contains('.') ? name.split('.').last : 'png';
      final updated = await ref
          .read(clubRepositoryProvider)
          .uploadLogo(bytes, ext, club.id);
      if (!mounted) return;
      _adoptClub(updated);
      _showMessage('Logo enregistré.');
    } catch (_) {
      if (mounted) {
        _showMessage(
          'Le logo n’a pas pu être envoyé (image JPEG, PNG ou WebP, 5 Mo max).',
        );
      }
    } finally {
      if (mounted) setState(() => _savingLogo = false);
    }
  }

  Future<void> _removeLogo() async {
    if (_savingLogo) return;
    setState(() => _savingLogo = true);
    try {
      final updated = await ref.read(clubRepositoryProvider).removeLogo();
      if (!mounted) return;
      _adoptClub(updated);
      _showMessage('Logo retiré.');
    } catch (_) {
      if (mounted) _showMessage('Le logo n’a pas pu être retiré.');
    } finally {
      if (mounted) setState(() => _savingLogo = false);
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

  void _showInfo(String title, String description) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => PfDialogue(
        title: Text(title),
        content: SingleChildScrollView(child: Text(description)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  static const double _stepperInlineMinWidth = 420;

  /// Première phrase de l'aide, sur une à deux lignes : la personne la lit
  /// sans rien ouvrir. Un appui ouvre le texte complet.
  static String _shortHelp(String text) {
    final flat = text.replaceAll('\n', ' ').trim();
    final end = flat.indexOf(RegExp(r'[.!?](\s|$)'));
    final first = end == -1 ? flat : flat.substring(0, end + 1);
    return first.length > 110
        ? '${first.substring(0, 107).trimRight()}…'
        : first;
  }

  /// [full] : pour les interrupteurs, dont toute la ligne bascule au toucher.
  /// Le texte est alors montré entier (trois lignes au plus) et ne s'ouvre pas.
  Widget _help(String key, String title, String description,
      {bool full = false}) {
    final theme = Theme.of(context);
    final text = Text(
      full ? description.split('\n').first : _shortHelp(description),
      maxLines: full ? 3 : 2,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall?.copyWith(
        color: AppTheme.textSecondary,
      ),
    );
    if (full) {
      return Padding(
        key: ValueKey('club-help-$key'),
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        child: text,
      );
    }
    return InkWell(
      key: ValueKey('club-info-$key'),
      onTap: () => _showInfo(title, description),
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 6),
        child: text,
      ),
    );
  }

  Widget _labelWithInfo(String key, String label, String description) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WordSafeText(label),
          _help(key, label, description),
        ],
      );

  // Recherche aussi sans accents et dans les descriptions des options.
  static String _normalizedSearch(String text) => text
      .trim()
      .toLowerCase()
      .replaceAll(RegExp('[àâäáã]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îïí]'), 'i')
      .replaceAll(RegExp('[ôöó]'), 'o')
      .replaceAll(RegExp('[ùûüú]'), 'u')
      .replaceAll('ç', 'c');

  bool _searchMatches(String text) {
    final query = _normalizedSearch(_settingsSearch);
    return query.isEmpty || _normalizedSearch(text).contains(query);
  }

  static const Map<String, String> _sectionTitles = {
    'identity': 'Identité et maillots',
    'contact': 'Coordonnées du club',
    'squad': 'Effectif et convocations',
    'matches': 'Matchs et Live',
    'composition': 'Composition et vidéo',
    'live': 'Live : outils du coach',
    'predictions': 'Pronostics',
    'rewards': 'Statistiques et récompenses',
    'other': 'Autres réglages',
    'members': 'Membres et invitations',
  };

  static const Map<String, String> _searchHints = {
    'identity': 'nom du club nom court écusson logo couleurs maillots',
    'squad': 'convoqués nombre de joueurs liste attente',
    'matches': 'terrain adresse domicile',
    'rewards': 'catalogue seuils badges bilan de fin de saison stats affichées',
    'members': 'code invitation inscrire membres',
    'contact':
        'adresse postale e-mail mail téléphone responsable président site rna siret',
  };

  bool _sectionMatches(String category, String title) {
    if (_settingsSearch.trim().isEmpty) return true;
    if (_searchMatches(title) || _searchMatches(_searchHints[category] ?? '')) {
      return true;
    }
    for (final module in ClubModule.values) {
      if (_moduleCategory(module) == category &&
          _searchMatches(
              '${module.label} ${module.description} ${module.key}')) {
        return true;
      }
    }
    for (final rule in _rules) {
      if (_isRelevantRule(rule) &&
          _ruleCategory(rule) == category &&
          _searchMatches('${rule.label} ${rule.description} ${rule.key}')) {
        return true;
      }
    }
    return false;
  }

  Widget _section(
    String key,
    String title,
    List<Widget> children,
  ) {
    if (!_sectionMatches(key, title)) return const SizedBox.shrink();
    final query = _normalizedSearch(_settingsSearch);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 10),
      child: ExpansionTile(
        // Le changement de recherche réouvre les sections filtrées.
        key: ValueKey(
            query.isEmpty ? 'club-section-$key' : 'club-section-$key-$query'),
        initiallyExpanded: key == widget.openSection || query.isNotEmpty,
        // Pas d'icône à gauche : le titre dit déjà de quoi il s'agit.
        title: Text(title),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ],
      ),
    );
  }

  String _moduleCategory(ClubModule module) {
    if (module == ClubModule.weather || module == ClubModule.liveMode) {
      return 'matches';
    }
    if (module == ClubModule.predictions) return 'predictions';
    if (module == ClubModule.statistics ||
        module == ClubModule.manOfTheMatch ||
        module == ClubModule.badges ||
        module == ClubModule.seasonWrapped) {
      return 'rewards';
    }
    return 'other';
  }

  /// Section des Réglages où chaque règle est rangée : sous la
  /// fonctionnalité qu'elle règle.
  static const Map<String, String> _ruleSections = {
    ClubRules.featuresOpenDaysKey: 'squad',
    ClubRules.featuresOpenHourKey: 'squad',
    'notify_availability_open': 'squad',
    'notify_availability_reminders': 'squad',
    ClubRules.waitlistModeKey: 'squad',
    ClubRules.waitlistPriorityEnabledKey: 'squad',
    'notify_convocation': 'squad',
    'notify_composition': 'squad',
    ClubRules.correctionWindowHoursKey: 'matches',
    ClubRules.showCrestInFixturesKey: 'matches',
    'match_duration_minutes': 'matches',
    ClubRules.livePilotModeKey: 'live',
    'notify_live_kickoff': 'live',
    'notify_live_goals': 'live',
    'notify_match_changes': 'matches',
    'notify_prediction_reminder': 'predictions',
    'motm_window_hours': 'rewards',
    ClubRules.motmSelfVoteKey: 'rewards',
    'notify_motm_open': 'rewards',
    'notify_motm_result': 'rewards',
    'notify_badges': 'rewards',
    ClubRules.wrappedMusicKey: 'rewards',
    ClubRules.wrappedStatsMaskKey: 'rewards',
    ClubRules.yearWrappedOpenNowKey: 'rewards',
    ClubRules.yearCeremonyEnabledKey: 'rewards',
    ClubRules.yearCeremonyDaysKey: 'rewards',
    ClubRules.yearCeremonyEndHourKey: 'rewards',
    'notify_admin_signups': 'members',
  };

  /// Fonctionnalité dont dépend une règle : quand elle est désactivée, la
  /// règle reste visible mais grisée.
  static ClubModule? _ruleModule(String key) {
    if (key.startsWith('prediction_') ||
        key.startsWith('odds_') ||
        key == 'notify_prediction_reminder') {
      return ClubModule.predictions;
    }
    if (ClubFeature.forKey(key)?.section == 'live') return ClubModule.liveMode;
    if (key == ClubRules.livePilotModeKey ||
        key == 'notify_live_kickoff' ||
        key == 'notify_live_goals') {
      return ClubModule.liveMode;
    }
    if (key == 'notify_motm_winner') return ClubModule.manOfTheMatch;
    if (key.startsWith('motm_') || key.startsWith('notify_motm_')) {
      return ClubModule.manOfTheMatch;
    }
    if (key == 'notify_badges') return ClubModule.badges;
    if (key == ClubRules.wrappedMusicKey ||
        key == ClubRules.yearWrappedOpenNowKey ||
        key == ClubRules.wrappedStatsMaskKey) {
      return ClubModule.seasonWrapped;
    }
    return null;
  }

  String _ruleCategory(ClubRule rule) {
    final feature = ClubFeature.forKey(rule.key);
    if (feature != null) return feature.section;
    final section = _ruleSections[rule.key];
    if (section != null) return section;
    if (rule.key.startsWith('prediction_') || rule.key.startsWith('odds_')) {
      return 'predictions';
    }
    return 'other';
  }

  static const _ruleParents = <String, String>{
    'live_assists': 'live_scorers',
    'live_own_goals': 'live_scorers',
    'composition_video_autoplay': 'composition_video',
    'composition_video_notification_replay': 'composition_video_autoplay',
    'notify_availability_j3': 'notify_availability_reminders',
    'notify_availability_j1': 'notify_availability_reminders',
    'notify_live_full_time': 'notify_live_kickoff',
    'notify_live_goal_us': 'notify_live_goals',
    'notify_live_goal_them': 'notify_live_goals',
    'notify_match_cancelled': 'notify_match_changes',
    'notify_match_rescheduled_date': 'notify_match_changes',
    'notify_match_rescheduled_time': 'notify_match_changes',
    'notify_convocation_promoted': 'notify_convocation',
    'notify_convocation_demoted': 'notify_convocation',
    'notify_motm_winner': 'notify_motm_result',
  };

  bool _parentDisabled(String key) {
    final parent = _ruleParents[key];
    if (parent == null) return false;
    for (final rule in _rules) {
      if (rule.key == parent && rule.value == 0) return true;
    }
    return _parentDisabled(parent);
  }

  bool _ruleLocked(ClubRule rule) {
    final module = _ruleModule(rule.key);
    return _parentDisabled(rule.key) ||
        _pendingRules.contains(rule.key) ||
        (module != null && !_modules.isEnabled(module));
  }

  String _ruleInfo(ClubRule rule) {
    final module = _ruleModule(rule.key);
    final lines = [
      rule.description,
      if (_parentDisabled(rule.key))
        'Désactivé : active d’abord le réglage parent.'
      else if (module != null && !_modules.isEnabled(module))
        'Désactivé : active «\u00A0${module.label}\u00A0».'
      else
        'Valeur par défaut : ${_ruleValueLabel(rule, rule.defaultValue)}',
    ];
    return lines.join('\n\n');
  }

  // Réglages sans effet : aucune relance J-3 / J-1 n'est envoyée par le
  // serveur (seule l'ouverture et la relance manuelle existent).
  static const _hiddenRuleKeys = <String>{
    'notify_availability_reminders',
    'notify_availability_j3',
    'notify_availability_j1',
    // Réglés dans l'écran Saison.
    ClubRules.yearWrappedOpenNowKey,
    ClubRules.yearCeremonyEnabledKey,
    ClubRules.yearCeremonyDaysKey,
    ClubRules.yearCeremonyEndHourKey,
    ClubRules.wrappedMusicKey,
    ClubRules.wrappedStatsMaskKey,
  };

  bool _isRelevantRule(ClubRule rule) => !_hiddenRuleKeys.contains(rule.key);

  List<Widget> _modulesFor(String category) => [
        for (final module in ClubModule.values)
          if (_moduleCategory(module) == category &&
              (_searchMatches(_sectionTitles[category] ?? '') ||
                  _searchMatches(
                      '${module.label} ${module.description} ${module.key}')))
            PfSwitchTile(
              key: ValueKey('club-module-${module.key}'),
              label: module.label,
              help: _help(
                'module-${module.key}',
                module.label,
                module.description,
                full: true,
              ),
              hint: module.description,
              value: _modules.isEnabled(module),
              onChanged: _pendingModules.contains(module)
                  ? null
                  : (value) => _setModule(module, value),
            ),
      ];

  List<Widget> _rulesFor(String category) => [
        for (final rule in _rules)
          if (_isRelevantRule(rule) &&
              _ruleCategory(rule) == category &&
              (_searchMatches(_sectionTitles[category] ?? '') ||
                  _searchMatches(
                      '${rule.label} ${rule.description} ${rule.key}')))
            if (rule.key == ClubRules.waitlistModeKey)
              _waitlistModeTile(rule)
            else if (rule.key == ClubRules.wrappedStatsMaskKey)
              _wrappedStatsRuleTile(rule)
            else if (rule.unit == ClubRules.boolUnit)
              _boolRuleTile(rule)
            else if (rule.unit == ClubRules.modeUnit)
              _modeRuleTile(rule)
            else
              _numberRuleTile(rule),
      ];

  Widget _wrappedStatsRuleTile(ClubRule rule) {
    final current = rule.value;
    final count = WrappedStatOption.values
        .where((stat) => stat.enabledIn(current))
        .length;
    return ListTile(
      key: const ValueKey('club-rule-wrapped_stats_mask'),
      contentPadding: EdgeInsets.zero,
      title: _labelWithInfo(
        'rule-${rule.key}',
        'Quelles stats apparaissent au bilan de fin de saison\u00A0?',
        _ruleInfo(rule),
      ),
      subtitle: Text(
        '$count statistiques sur ${WrappedStatOption.values.length} '
        'sélectionnées',
      ),
      trailing: const Icon(Icons.tune_outlined),
      onTap: _ruleLocked(rule) ? null : () => _chooseWrappedStats(rule),
    );
  }

  Future<void> _chooseWrappedStats(ClubRule rule) async {
    var mask = rule.value;
    final selected = await showDialog<int>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => PfDialogue(
          title: const Text('Statistiques du bilan de fin de saison'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final stat in WrappedStatOption.values)
                    CheckboxListTile(
                      key: ValueKey('wrapped-stat-${stat.name}'),
                      title: Text(stat.label),
                      subtitle: Text(stat.description),
                      controlAffinity: ListTileControlAffinity.leading,
                      value: stat.enabledIn(mask),
                      onChanged: (checked) => updateDialog(() {
                        if (checked == true) {
                          mask |= stat.bit;
                        } else {
                          mask &= ~stat.bit;
                        }
                      }),
                    ),
                  if (mask == 0)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text('Choisis au moins une statistique.'),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: mask == 0
                  ? null
                  : () => Navigator.of(dialogContext).pop(mask),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || selected == null || selected == rule.value) return;
    await _setRule(rule, selected);
  }

  Widget _boolRuleTile(ClubRule rule) => PfSwitchTile(
        key: ValueKey('club-rule-${rule.key}'),
        label: rule.label,
        help: _help(
          'rule-${rule.key}',
          rule.label,
          rule.description,
          full: true,
        ),
        hint: rule.description.split('\n').first,
        value: rule.value == 1,
        onChanged:
            _ruleLocked(rule) ? null : (value) => _setRule(rule, value ? 1 : 0),
      );

  Widget _modeRuleTile(ClubRule rule) {
    final labels = ClubRules.modeLabels[rule.key] ??
        [for (var i = rule.min; i <= rule.max; i++) '$i'];
    final locked = _ruleLocked(rule);
    return Padding(
      key: ValueKey('club-rule-${rule.key}'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _labelWithInfo('rule-${rule.key}', rule.label, _ruleInfo(rule)),
          DropdownButton<int>(
            key: ValueKey('club-rule-${rule.key}-select'),
            value: rule.value.clamp(0, labels.length - 1),
            isExpanded: true,
            items: [
              for (var i = 0; i < labels.length; i++)
                DropdownMenuItem(value: i, child: Text(labels[i])),
            ],
            onChanged: locked
                ? null
                : (selected) {
                    if (selected == null || selected == rule.value) return;
                    _setRule(rule, selected);
                  },
          ),
          if (rule.key == ClubRules.livePilotModeKey && rule.value == 3)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('club-rule-live_pilot_mode-choose'),
                onPressed: locked ? null : _chooseLivePilots,
                icon: const Icon(Icons.group_outlined),
                label: const Text('Choisir les personnes'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _chooseLivePilots() async {
    final repository = ref.read(rosterRepositoryProvider);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final List<LinkableProfile> profiles;
    final Set<String> chosen;
    try {
      profiles = await repository.fetchLinkableProfiles();
      chosen = await repository.fetchLivePilotMembers();
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Impossible de charger la liste.')),
      );
      return;
    }
    if (!mounted) return;
    final selection = {...chosen};
    final names = linkableNames(profiles);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, updateDialog) => PfDialogue(
          title: const Text('Qui peut piloter le Live\u00A0?'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final profile in profiles)
                    CheckboxListTile(
                      key: ValueKey('live-pilot-${profile.id}'),
                      title: Text(names[profile.id]!),
                      value: selection.contains(profile.id),
                      onChanged: (value) => updateDialog(() {
                        if (value == true) {
                          selection.add(profile.id);
                        } else {
                          selection.remove(profile.id);
                        }
                      }),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await repository.setLivePilotMembers(selection);
      messenger?.showSnackBar(
        const SnackBar(content: Text('Liste enregistrée.')),
      );
    } catch (_) {
      messenger?.showSnackBar(
        const SnackBar(content: Text('Enregistrement impossible. Réessaie.')),
      );
    }
  }

  Widget _numberRuleTile(ClubRule rule) {
    // Durées, délais, points : un petit champ où l'on tape la valeur. Les
    // multiplicateurs (cotes) gardent leurs boutons − / + : leur valeur est
    // enregistrée en dixièmes et s'affiche « × 1,5 ».
    if (rule.unit != ClubRules.multiplierUnit) {
      return Padding(
        key: ValueKey('club-rule-${rule.key}'),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _labelWithInfo(
                'rule-${rule.key}',
                rule.label,
                _ruleInfo(rule),
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: ClubNumberField(
                key: ValueKey('club-rule-${rule.key}-field'),
                label: rule.label,
                value: rule.value,
                min: rule.min,
                max: rule.max,
                unit: rule.unit,
                onChanged:
                    _ruleLocked(rule) ? null : (value) => _setRule(rule, value),
              ),
            ),
          ],
        ),
      );
    }
    int stepped({required bool up}) => ClubRules.stepValue(
          rule.key,
          rule.value,
          up: up,
          min: rule.min,
          max: rule.max,
        );
    final locked = _ruleLocked(rule);
    final valueLabel = _ruleValueLabel(rule, rule.value);
    final canDecrease = !locked && rule.value > rule.min;
    final canIncrease = !locked && rule.value < rule.max;
    // Pas de ListTile : il fusionnait libellé, valeur et boutons dans un
    // seul nœud d'accessibilité. La valeur est un nœud à part, annoncée avec
    // le nom du réglage, et chaque bouton dit ce qu'il règle. Sous 420 px,
    // les boutons passent sous le libellé pour ne pas couper ses mots.
    final stepper = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          key: ValueKey('club-rule-${rule.key}-minus'),
          tooltip: 'Diminuer : ${rule.label}',
          icon: const Icon(Icons.remove_circle_outlined),
          onPressed:
              canDecrease ? () => _setRule(rule, stepped(up: false)) : null,
        ),
        Semantics(
          key: ValueKey('club-rule-${rule.key}-value'),
          container: true,
          label: rule.label,
          value: valueLabel,
          excludeSemantics: true,
          child: Text(valueLabel),
        ),
        IconButton(
          key: ValueKey('club-rule-${rule.key}-plus'),
          tooltip: 'Augmenter : ${rule.label}',
          icon: const Icon(Icons.add_circle_outlined),
          onPressed:
              canIncrease ? () => _setRule(rule, stepped(up: true)) : null,
        ),
      ],
    );
    final title = ExcludeSemantics(
      excluding: false,
      child: _labelWithInfo('rule-${rule.key}', rule.label, _ruleInfo(rule)),
    );
    return LayoutBuilder(
      key: ValueKey('club-rule-${rule.key}'),
      builder: (context, constraints) {
        if (constraints.maxWidth >= _stepperInlineMinWidth) {
          return ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(
              children: [Expanded(child: title), stepper],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title,
              Align(alignment: Alignment.centerRight, child: stepper),
            ],
          ),
        );
      },
    );
  }

  String _ruleValueLabel(ClubRule rule, int value) {
    if (rule.unit == ClubRules.multiplierUnit) {
      return ClubRules.formatMultiplier(value);
    }
    if (rule.unit == ClubRules.boolUnit) return value == 1 ? 'oui' : 'non';
    if (rule.unit == ClubRules.modeUnit) {
      final labels = ClubRules.modeLabels[rule.key];
      if (labels != null && value >= 0 && value < labels.length) {
        return labels[value];
      }
    }
    return '$value ${rule.unit}';
  }

  Widget _waitlistModeTile(ClubRule rule) {
    final current = WaitlistMode.fromValue(rule.value);
    final pending = _pendingRules.contains(rule.key);
    final info = [
      rule.description,
      for (final mode in WaitlistMode.values)
        '${mode.label} : ${mode.description}',
      'Au coup d’envoi, un joueur présent non retenu reçoit +1. '
          'Le compteur repart à zéro à chaque saison.',
    ].join('\n\n');
    return Padding(
      key: ValueKey('club-rule-${rule.key}'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _labelWithInfo('rule-${rule.key}', rule.label, info),
          DropdownButton<WaitlistMode>(
            key: ValueKey('club-rule-${rule.key}-select'),
            value: current,
            isExpanded: true,
            items: [
              for (final mode in WaitlistMode.values)
                DropdownMenuItem(value: mode, child: Text(mode.label)),
            ],
            onChanged: pending
                ? null
                : (selected) {
                    if (selected == null || selected == current) return;
                    _setRule(rule, selected.value);
                  },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      hasChanges: _hasUnsavedChanges,
      confirm: confirmDiscardEdits,
      child: NouveauDesign.actif
          ? _nuit()
          : Scaffold(
              appBar: PfAppBar(title: const Text('Réglages du club')),
              body: _buildBody(context),
              bottomNavigationBar: _loading || _club == null
                  ? null
                  : ListenableBuilder(
                      listenable: Listenable.merge([
                        _nameController,
                        _shortNameController,
                        _homeAddressController,
                        _contactNameController,
                        _contactEmailController,
                        _contactPhoneController,
                        _postalAddressController,
                        _websiteController,
                        _registrationNumberController,
                      ]),
                      builder: (context, _) {
                        if (!_hasUnsavedChanges() && !_savingAny) {
                          return const SizedBox.shrink();
                        }
                        return SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                            child: FilledButton(
                              key: const Key('club-settings-save'),
                              onPressed: _savingAny ? null : _saveAll,
                              child: Text(
                                _savingAny ? 'Enregistrement…' : 'Enregistrer',
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) return const Center(child: PfProgressIndicator());
    final club = _club;
    if (_loadError != null || club == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Impossible de charger les réglages du club.'),
              const SizedBox(height: 12),
              FilledButton(onPressed: _load, child: const Text('Réessayer')),
            ],
          ),
        ),
      );
    }
    final theme = Theme.of(context);
    return ListView(
      key: const Key('club-settings-list'),
      padding: const EdgeInsets.all(12),
      children: [
        TextField(
          key: const Key('club-settings-search'),
          controller: _settingsSearchController,
          onChanged: (value) => setState(() => _settingsSearch = value),
          decoration: InputDecoration(
            labelText: 'Rechercher un réglage',
            prefixIcon: const Icon(Icons.search_outlined),
            suffixIcon: _settingsSearch.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer la recherche',
                    icon: const Icon(Icons.close_outlined),
                    onPressed: () => setState(() {
                      _settingsSearchController.clear();
                      _settingsSearch = '';
                    }),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (_settingsSearch.trim().isNotEmpty &&
            !_sectionTitles.entries.any(
              (e) => _sectionMatches(e.key, e.value),
            ))
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('Aucun réglage trouvé.'),
          ),
        _section('identity', 'Identité et maillots', [
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  key: const Key('club-settings-name'),
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nom du club',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextField(
                  key: const Key('club-settings-short-name'),
                  controller: _shortNameController,
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Nom court',
                    helperText: '2 à 12 lettres',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _labelWithInfo(
            'logo',
            'Écusson du club',
            'Écusson affiché dans l’application. Image JPEG, PNG ou WebP, de préférence carrée.',
          ),
          const SizedBox(height: 8),
          const SizedBox(height: 12),
          Row(
            children: [
              Image(image: ClubIdentity.crestImage, width: 56, height: 56),
              const SizedBox(width: 16),
              Expanded(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonal(
                      key: const Key('club-logo-pick'),
                      onPressed: _savingLogo ? null : _pickLogo,
                      child: Text(_savingLogo ? 'Envoi…' : 'Choisir un logo'),
                    ),
                    if (club.logoPath != null)
                      OutlinedButton(
                        key: const Key('club-logo-remove'),
                        onPressed: _savingLogo ? null : _removeLogo,
                        child: const Text('Retirer'),
                      ),
                  ],
                ),
              ),
            ],
          ),
          ListTile(
            key: const ValueKey('club-kits-entry'),
            contentPadding: EdgeInsets.zero,
            title: _labelWithInfo(
              'kits',
              'Maillots du club',
              'Choisis les tenues des joueurs et des gardiens. Elles sont '
                  'utilisées dans les compositions et les matchs.',
            ),
            trailing: const Icon(Icons.chevron_right_outlined),
            onTap: () => context.push('/admin/club/maillots'),
          ),
        ]),
        _section(
          'contact',
          'Coordonnées du club',
          [
            const SizedBox(height: 4),
            TextField(
              key: const Key('club-contact-name'),
              controller: _contactNameController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Personne à contacter',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('club-contact-email'),
              controller: _contactEmailController,
              textInputAction: TextInputAction.next,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'E-mail du club',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('club-contact-phone'),
              controller: _contactPhoneController,
              textInputAction: TextInputAction.next,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Téléphone',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('club-contact-address'),
              controller: _postalAddressController,
              textInputAction: TextInputAction.next,
              keyboardType: TextInputType.streetAddress,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 300,
              decoration: const InputDecoration(
                labelText: 'Adresse postale du club (siège)',
              ),
            ),
            const SizedBox(height: 4),
            TextField(
              key: const Key('club-contact-website'),
              controller: _websiteController,
              textInputAction: TextInputAction.next,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Site internet ou page du club',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('club-contact-registration'),
              controller: _registrationNumberController,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'N° RNA ou SIRET de l’association',
                helperText:
                    'Facultatif. RNA (W + 9 chiffres), SIREN (9) ou SIRET (14). '
                    'Il apparaît sur les factures.',
              ),
            ),
          ],
        ),
        _section('squad', 'Effectif et convocations', [
          const SizedBox(height: 8),
          Padding(
            key: const Key('club-usual-squad-size'),
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _labelWithInfo(
                    'quota',
                    'Convoqués par défaut',
                    'Nombre prévu à la création d’un match (1 à 30). '
                        'Peut être modifié par rencontre.',
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: ClubNumberField(
                    key: const Key('club-usual-squad-size-field'),
                    label: 'Convoqués par défaut',
                    value: _usualSquadSize,
                    min: 1,
                    max: 30,
                    unit: '',
                    onChanged:
                        _savingUsualSquadSize ? null : _saveUsualSquadSize,
                  ),
                ),
              ],
            ),
          ),
          ..._rulesFor('squad'),
        ]),
        _section('matches', 'Matchs et Live', [
          const SizedBox(height: 8),
          const SizedBox(height: 12),
          TextField(
            key: const Key('club-settings-home-address'),
            controller: _homeAddressController,
            maxLength: 200,
            keyboardType: TextInputType.streetAddress,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Adresse du terrain',
              helperText: 'Proposée par défaut pour les matchs à domicile.',
            ),
          ),
          ..._modulesFor('matches'),
          ..._rulesFor('matches'),
        ]),
        _section(
          'composition',
          'Composition et vidéo',
          [..._rulesFor('composition')],
        ),
        _section('live', 'Live : outils du coach', [
          ..._rulesFor('live'),
        ]),
        _section('predictions', 'Pronostics', [
          ..._modulesFor('predictions'),
          ..._rulesFor('predictions'),
        ]),
        _section(
          'rewards',
          'Statistiques et récompenses',
          [
            ..._modulesFor('rewards'),
            ..._rulesFor('rewards'),
            ListTile(
              key: const Key('club-settings-badge-catalogue'),
              title: const Text('Catalogue et seuils des badges'),
              subtitle: _modules.isEnabled(ClubModule.badges)
                  ? null
                  : const Text(
                      'Active d’abord «\u00A0Badges\u00A0» ci-dessus.'),
              trailing: const Icon(Icons.chevron_right_outlined),
              onTap: _modules.isEnabled(ClubModule.badges)
                  ? () => context.push('/admin/badges')
                  : null,
            ),
          ],
        ),
        if (ClubModule.values.any((m) => _moduleCategory(m) == 'other') ||
            _rules.any(
              (r) => _isRelevantRule(r) && _ruleCategory(r) == 'other',
            ))
          _section('other', 'Autres réglages', [
            ..._modulesFor('other'),
            ..._rulesFor('other'),
          ]),
        _section(
          'members',
          'Membres et invitations',
          [
            _labelWithInfo(
              'invite',
              'Code d’invitation',
              'Lien ou code à donner aux futurs membres. L’administrateur valide ensuite les inscriptions.',
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SelectableText(
                club.inviteCode,
                key: const Key('club-settings-invite-code'),
                style: theme.textTheme.headlineSmall?.copyWith(
                  letterSpacing: 2,
                ),
              ),
            ),
            const SizedBox(height: 4),
            InviteCodeValidity(
              key: const Key('club-settings-invite-validity'),
              expiresAt: club.inviteCodeExpiresAt,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                FilledButton.tonal(
                  onPressed: _copyInviteLink,
                  child: const Text('Copier le lien d’inscription'),
                ),
                OutlinedButton(
                  onPressed: _renewingCode ? null : _renewInviteCode,
                  child: const Text('Changer le code'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._rulesFor('members'),
          ],
        ),
      ],
    );
  }
}

/// Durée de validité d'un code d'invitation renouvelé (règle de la base).
const Duration inviteCodeValidity = Duration(days: 30);

/// Dit jusqu'à quand le code d'invitation fonctionne : sans cette ligne, un
/// code partagé en septembre cessait de marcher en octobre sans que
/// l'administrateur le sache (le joueur voyait « code inconnu »).
class InviteCodeValidity extends StatelessWidget {
  const InviteCodeValidity({super.key, required this.expiresAt, this.now});

  final DateTime? expiresAt;

  /// Instant de référence (les tests le fixent).
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final end = expiresAt;
    final expired = end != null && !end.isAfter(now ?? ServerClock.now());
    final String text;
    if (end == null) {
      text = 'Ce code n’a pas de date de fin.';
    } else if (expired) {
      text = 'Ce code a expiré le ${_longDate(end)} : les nouveaux joueurs '
          'ne peuvent plus s’inscrire. Change le code pour en obtenir un '
          'nouveau.';
    } else {
      text = 'Valable jusqu’au ${_longDate(end)}.';
    }
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: expired
            ? theme.colorScheme.error
            : theme.colorScheme.onSurfaceVariant,
      ),
    );
  }

  static String _longDate(DateTime value) {
    final local = value.toClub();
    final day = local.day == 1 ? '1er' : '${local.day}';
    return '$day ${AppFormats.monthLong(value).toLowerCase()} ${local.year}';
  }
}
