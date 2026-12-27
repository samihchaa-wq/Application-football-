import 'dart:typed_data';

import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/player_photo_mode_picker.dart';
import 'package:petit_filet/core/storage/player_photo_mode.dart';
import 'package:petit_filet/core/security/password_policy.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/photo_crop_preview.dart';
import 'package:petit_filet/features/auth/data/account_email_repository.dart';
import 'package:petit_filet/features/auth/domain/auth_profile.dart';
import 'package:petit_filet/features/auth/presentation/auth_state.dart';
import 'package:petit_filet/features/auth/presentation/two_factor_prompt.dart';
import 'package:petit_filet/features/avatar/data/avatar_repository.dart';
import 'package:petit_filet/features/avatar/presentation/mon_avatar_page.dart';
import 'package:petit_filet/features/avatar/presentation/visage_avatar.dart';
import 'package:petit_filet/features/profile/data/personal_data_repository.dart';
import 'package:petit_filet/features/profile/presentation/my_data_section.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/composition_pitch.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

part 'profile_nuit.dart';

class ProfilePage extends ConsumerStatefulWidget {
  const ProfilePage({super.key});

  @override
  ConsumerState<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends ConsumerState<ProfilePage> {
  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _surnomController;
  final _phoneController = TextEditingController();
  // Téléphone : chargé à part. Tant qu'il n'est pas lu, on ne le renvoie
  // pas, pour ne jamais effacer une valeur existante.
  PrivateDetails? _savedDetails;
  bool _detailsFailed = false;
  String? _phoneError;
  String? _localError;
  // Les erreurs de saisie sont portées par le champ concerné
  // (InputDecoration.errorText) : un texte voisin est bien lu par les lecteurs
  // d'écran, mais sans jamais être rattaché au champ qu'il décrit.
  String? _firstNameError;
  String? _lastNameError;
  String? _surnomError;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(authControllerProvider).profile;
    _firstNameController = TextEditingController(
      text: profile?.firstName ?? '',
    );
    _lastNameController = TextEditingController(text: profile?.lastName ?? '');
    _surnomController = TextEditingController(text: profile?.surnom ?? '');
    _loadPrivateDetails();
  }

  Future<void> _loadPrivateDetails() async {
    try {
      final details =
          await ref.read(personalDataRepositoryProvider).fetchPrivateDetails();
      if (!mounted) return;
      setState(() {
        _savedDetails = details;
        _detailsFailed = false;
        _phoneController.text = details.phone ?? '';
      });
    } catch (_) {
      if (mounted) setState(() => _detailsFailed = true);
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _surnomController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  /// Vrai si un champ diffère de ce qui est enregistré.
  bool _hasUnsavedChanges() {
    final profile = ref.read(authControllerProvider).profile;
    if (_firstNameController.text.trim() != (profile?.firstName ?? '')) {
      return true;
    }
    if (_lastNameController.text.trim() != (profile?.lastName ?? '')) {
      return true;
    }
    if (_surnomController.text.trim() != (profile?.surnom ?? '')) return true;
    final saved = _savedDetails;
    if (saved == null) return false;
    return _phoneController.text.trim() != (saved.phone ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return UnsavedChangesGuard(
      hasChanges: _hasUnsavedChanges,
      confirm: confirmDiscardEdits,
      saving: ref.watch(authControllerProvider).isBusy,
      child: NouveauDesign.actif ? _nuit() : _buildPage(context),
    );
  }

  void _redessine(VoidCallback change) => setState(change);

  Widget _buildPage(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final profile = authState.profile;
    final busy = authState.isBusy;
    final displayName = profile?.fullName.isNotEmpty == true
        ? profile!.fullName
        : 'Profil utilisateur';
    final photoActionLabel = (profile?.photoUrl ?? '').trim().isEmpty
        ? 'Ajouter une photo de profil'
        : 'Modifier la photo de profil';

    return Scaffold(
      appBar: PfAppBar(title: const Text('Profil')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 700;
          final avatarSize = compact ? 74.0 : 82.0;
          final sectionGap = compact ? 12.0 : 16.0;
          final fieldGap = compact ? 6.0 : 8.0;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              compact ? 4 : 8,
              16,
              compact ? 10 : 16,
            ),
            children: [
              Semantics(
                container: true,
                explicitChildNodes: true,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compact ? 12 : 14,
                    vertical: compact ? 10 : 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surface,
                    borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                    border: Border.all(
                      color: AppTheme.outline.withValues(alpha: .56),
                    ),
                  ),
                  child: Row(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          // Photo affichée seule, sans pastille ronde autour :
                          // les photos de joueurs sont détourées.
                          PlayerAvatar(
                            photoUrl: profile?.photoUrl,
                            name: profile?.displayName ?? '',
                            lastName: profile?.lastName,
                            isGoalkeeper: profile?.isGoalkeeper == true,
                            size: avatarSize,
                          ),
                          Positioned(
                            right: -2,
                            bottom: -1,
                            child: Tooltip(
                              message: photoActionLabel,
                              child: Semantics(
                                button: true,
                                enabled: !busy,
                                child: Material(
                                  color: AppTheme.primary,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    customBorder: const CircleBorder(),
                                    onTap: busy ? null : _pickAndUploadPhoto,
                                    child: Padding(
                                      padding: EdgeInsets.all(compact ? 7 : 8),
                                      child: Icon(
                                        Icons.photo_camera_outlined,
                                        size: compact ? 15 : 16,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: -.25,
                                  ),
                            ),
                            const SizedBox(height: 7),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if ((profile?.username ?? '').isNotEmpty)
                                  _ProfileMetaChip(
                                    label: profile!.username!,
                                  ),
                                _ProfileMetaChip(
                                  label: profile == null
                                      ? 'Rôle inconnu'
                                      : profile.role.label,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: sectionGap),
              Card(
                child: Padding(
                  padding: EdgeInsets.all(compact ? 10 : 12),
                  child: Column(
                    children: [
                      TextField(
                        controller: _firstNameController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Prénom',
                          errorText: _firstNameError,
                          isDense: true,
                        ),
                      ),
                      SizedBox(height: fieldGap),
                      TextField(
                        controller: _lastNameController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Nom',
                          errorText: _lastNameError,
                          isDense: true,
                        ),
                      ),
                      SizedBox(height: fieldGap),
                      TextField(
                        controller: _surnomController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Surnom (optionnel)',
                          errorText: _surnomError,
                          isDense: true,
                        ),
                      ),
                      SizedBox(height: fieldGap),
                      TextField(
                        key: const Key('profile-phone'),
                        controller: _phoneController,
                        enabled: _savedDetails != null,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: 'Téléphone (optionnel)',
                          helperText:
                              'Visible seulement par les administrateurs du club.',
                          errorText: _phoneError,
                          isDense: true,
                        ),
                      ),
                      if (_detailsFailed)
                        Padding(
                          padding: EdgeInsets.only(top: fieldGap),
                          child: Text(
                            'Téléphone indisponible pour le moment.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: compact ? 10 : 12),
              OutlinedButton(
                onPressed: busy ? null : () => _changePassword(context),
                child: const Text('Changer le mot de passe'),
              ),
              SizedBox(height: compact ? 6 : 8),
              OutlinedButton(
                onPressed: busy ? null : () => _editEmail(context, profile),
                child: Text(_emailLabel(profile)),
              ),
              SizedBox(height: compact ? 6 : 8),
              FilledButton(
                onPressed: busy ? null : _saveProfile,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy) ...[
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: PfProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 8),
                    ],
                    const Flexible(
                      child: Text(
                        'Enregistrer les modifications',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
              if (_localError != null || authState.error != null) ...[
                SizedBox(height: compact ? 6 : 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .colorScheme
                        .error
                        .withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(AppTheme.radiusSm),
                    border: Border.all(
                      color: Theme.of(context)
                          .colorScheme
                          .error
                          .withValues(alpha: .3),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outlined,
                        size: 18,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _localError ?? authState.error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              const MyDataSection(),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickAndUploadPhoto() async {
    final mode = await choosePlayerPhotoMode(
      context,
      current: PlayerPhotoMode.fromPhotoUrl(
        ref.read(authControllerProvider).profile?.photoUrl,
      ),
    );
    if (mode == null || !mounted) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    await _cadreEtEnvoie(bytes, mode);
  }

  Future<void> _cadreEtEnvoie(Uint8List bytes, PlayerPhotoMode choisi) async {
    var mode = choisi;
    final cropped = await cropProfilePhoto(
      context,
      bytes,
      mode: mode,
      requireTransparent: mode == PlayerPhotoMode.player,
      isGoalkeeper:
          ref.read(authControllerProvider).profile?.isGoalkeeper ?? false,
      surMode: (m) => mode = m,
    );
    if (cropped == null) return;
    await ref
        .read(authControllerProvider.notifier)
        .uploadPhoto(bytes: cropped, fileExt: 'png', mode: mode);
    if (!mounted) return;
    final error = ref.read(authControllerProvider).error;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ??
              (NouveauDesign.actif
                  ? 'Image enregistrée. Elle s’affiche partout.'
                  : 'Photo mise à jour.'),
        ),
      ),
    );
  }

  Future<void> _saveProfile() async {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final surnom = _surnomController.text.trim();
    const lettersOnly = 'Uniquement des lettres : ni emoji, ni chiffre, '
        'ni symbole.';
    String? nameError(String value, {required bool required}) {
      if (value.isEmpty) return required ? 'Ce champ est obligatoire.' : null;
      return isValidPersonName(value) ? null : lettersOnly;
    }

    final firstNameError = nameError(firstName, required: true);
    final lastNameError = nameError(lastName, required: true);
    final surnomError = nameError(surnom, required: false);
    final phone = _phoneController.text.trim();
    final phoneError = phone.isEmpty || phoneNumberPattern.hasMatch(phone)
        ? null
        : 'Numéro invalide : chiffres, espaces et «\u00A0+\u00A0» uniquement.';

    setState(() {
      _localError = null;
      _firstNameError = firstNameError;
      _lastNameError = lastNameError;
      _surnomError = surnomError;
      _phoneError = phoneError;
    });
    if (firstNameError != null ||
        lastNameError != null ||
        surnomError != null ||
        phoneError != null) {
      return;
    }
    await ref.read(authControllerProvider.notifier).updateProfile(
          firstName: firstName,
          lastName: lastName,
          surnom: surnom,
        );
    if (!mounted) return;
    // Un échec doit se voir : sans ce retour, un refus serveur était
    // indiscernable d'un enregistrement réussi. Le bandeau d'erreur du corps
    // de l'écran affiche déjà le détail, le SnackBar signale l'événement.
    var error = ref.read(authControllerProvider).error;
    error ??= await _savePrivateDetails(phone);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? 'Profil enregistré.')));
  }

  /// Enregistre le téléphone s'il a changé.
  /// Renvoie un message d'erreur, ou null si tout va bien.
  Future<String?> _savePrivateDetails(String phone) async {
    final saved = _savedDetails;
    if (saved == null) return null;
    if ((saved.phone ?? '') == phone) return null;
    try {
      final updated =
          await ref.read(personalDataRepositoryProvider).savePrivateDetails(
                PrivateDetails(phone: phone.isEmpty ? null : phone),
              );
      if (mounted) setState(() => _savedDetails = updated);
      return null;
    } catch (_) {
      return 'Le téléphone n’a pas pu être enregistré.';
    }
  }

  String _emailLabel(AuthProfile? profile) {
    if (profile?.contactEmail != null) {
      return 'E-mail : ${profile!.contactEmail}';
    }
    if (profile?.pendingContactEmail != null) {
      return 'E-mail à confirmer : ${profile!.pendingContactEmail}';
    }
    return 'Ajouter une adresse e-mail';
  }

  Future<void> _editEmail(BuildContext context, AuthProfile? profile) async {
    final envoye = await showDialog<bool>(
      context: context,
      builder: (_) => ContactEmailDialog(
        confirmedEmail: profile?.contactEmail,
        pendingEmail: profile?.pendingContactEmail,
      ),
    );
    if (envoye != true || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Lien envoyé. Ouvre-le pour confirmer ton adresse.'),
      ),
    );
    // « À confirmer » apparaît tout de suite.
    await ref.read(authControllerProvider.notifier).refreshProfile();
  }

  Future<void> _changePassword(BuildContext context) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
    // Sans ce retour, un changement réussi ne se distinguait pas d'un refus.
    if (changed != true || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Mot de passe modifié.')),
    );
  }
}

class _ProfileMetaChip extends StatelessWidget {
  const _ProfileMetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: AppTheme.surfaceHigh,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTheme.outline.withValues(alpha: .44)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w400,
            ),
      ),
    );
  }
}

/// Changer le mot de passe. Un refus (mot de passe actuel faux, règle non
/// respectée, réseau coupé) s'affiche dans la fenêtre : la refermer obligeait
/// à retaper les trois champs.
class ChangePasswordDialog extends ConsumerStatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  ConsumerState<ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends ConsumerState<ChangePasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirmation = TextEditingController();
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  /// Nouveau design : l'erreur se lit sous le champ concerné.
  Widget _nuit() {
    final e = _error;
    final sous = e == null
        ? null
        : e == PasswordPolicy.validate(_next.text) ||
                e.startsWith('Choisis un mot de passe différent')
            ? _next
            : e.startsWith('Les deux mots de passe')
                ? _confirmation
                : _current;
    void efface(String _) => setState(() => _error = null);
    return NuitBoite(
      titre: 'Changer le mot de passe',
      contenu: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitMotDePasse(
              nom: 'Mot de passe actuel',
              controleur: _current,
              actif: !_sending,
              erreur: sous == _current ? e : null,
              surChange: efface,
            ),
            const SizedBox(height: 14),
            NuitMotDePasse(
              nom: 'Nouveau mot de passe',
              controleur: _next,
              neuf: true,
              actif: !_sending,
              aide: PasswordPolicy.helperText,
              erreur: sous == _next ? e : null,
              surChange: efface,
            ),
            const SizedBox(height: 14),
            NuitMotDePasse(
              nom: 'Confirmation',
              controleur: _confirmation,
              neuf: true,
              actif: !_sending,
              action: TextInputAction.done,
              erreur: sous == _confirmation ? e : null,
              surChange: efface,
              surEnvoi: (_) => _submit(),
            ),
          ],
        ),
      ),
      bas: NuitDuo(
        NuitBouton.noir(
          'Annuler',
          onTap: _sending ? null : () => Navigator.pop(context),
        ),
        NuitBouton.rouge('Modifier', occupe: _sending, onTap: _submit),
      ),
    );
  }

  Future<void> _submit() async {
    if (_sending) return;
    final error = PasswordPolicy.validate(_next.text) ??
        (_next.text != _confirmation.text
            ? 'Les deux mots de passe ne correspondent pas.'
            : _current.text.isEmpty
                ? 'Saisis ton mot de passe actuel.'
                : _current.text == _next.text
                    ? 'Choisis un mot de passe différent de l’ancien.'
                    : null);
    setState(() {
      _error = error;
      _sending = error == null;
    });
    if (error != null) return;
    final controller = ref.read(authControllerProvider.notifier);
    final changed = await controller.changePassword(
      currentPassword: _current.text,
      newPassword: _next.text,
      confirmTwoFactor: () => confirmTwoFactorForSensitiveAction(context, ref),
    );
    if (!mounted) return;
    if (changed) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _sending = false;
      _error =
          ref.read(authControllerProvider).error ?? 'Mot de passe inchangé.';
    });
    controller.clearError();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_sending,
      child: NouveauDesign.actif
          ? _nuit()
          : PfDialogue(
              scrollable: true,
              title: const Text('Changer le mot de passe'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Un AutofillGroup dédié + un seul champ marqué
                  // "newPassword" : avec deux champs identiquement tagués,
                  // certains navigateurs (Safari en particulier) confondent
                  // les deux champs après la confirmation et le premier
                  // redevient impossible à retoucher (le clavier ne se
                  // réaffiche plus).
                  AutofillGroup(
                    child: Column(
                      children: [
                        TextField(
                          controller: _current,
                          obscureText: true,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.password],
                          decoration: const InputDecoration(
                            labelText: 'Mot de passe actuel',
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _next,
                          obscureText: true,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: const InputDecoration(
                            labelText: 'Nouveau mot de passe',
                            helperText: PasswordPolicy.helperText,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _confirmation,
                          obscureText: true,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.newPassword],
                          decoration: const InputDecoration(
                            labelText: 'Confirmation',
                          ),
                          onSubmitted: (_) => _submit(),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: _sending ? null : () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: _sending ? null : _submit,
                  child: Text(_sending ? 'Modification…' : 'Modifier'),
                ),
              ],
            ),
    );
  }
}

/// Ajouter ou changer l'adresse e-mail du compte. Elle ne sert à retrouver le
/// compte qu'une fois confirmée par le lien envoyé.
class ContactEmailDialog extends ConsumerStatefulWidget {
  const ContactEmailDialog({super.key, this.confirmedEmail, this.pendingEmail});

  final String? confirmedEmail;
  final String? pendingEmail;

  @override
  ConsumerState<ContactEmailDialog> createState() => _ContactEmailDialogState();
}

class _ContactEmailDialogState extends ConsumerState<ContactEmailDialog> {
  late final TextEditingController _controller;
  final _passwordController = TextEditingController();
  bool _sending = false;
  bool _sent = false;
  String? _error;
  String? _passwordError;

  String get _email => _controller.text.trim().toLowerCase();

  /// Une session laissée ouverte ne suffit pas pour choisir l'adresse qui
  /// permet de reprendre le compte. Renvoyer le lien à l'adresse déjà en
  /// attente ne demande rien.
  bool get _needsPassword => _email != widget.pendingEmail?.toLowerCase();

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.pendingEmail ?? widget.confirmedEmail ?? '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Widget _nuit(String? confirme) => NuitBoite(
        titre: 'Adresse e-mail',
        texte: confirme != null
            ? 'Adresse confirmée. Si tu la remplaces, elle reste active '
                'jusqu’à la confirmation de la nouvelle.'
            : widget.pendingEmail != null
                ? 'Un lien t’a été envoyé. Ouvre-le pour confirmer ton '
                    'adresse. Rien reçu\u00A0? Regarde dans les courriers '
                    'indésirables.'
                : 'Elle sert à retrouver ton compte si tu perds ton mot de '
                    'passe. Un lien de confirmation te sera envoyé.',
        contenu: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              NuitChamp(
                nom: 'Adresse e-mail',
                controleur: _controller,
                actif: !_sending,
                clavier: TextInputType.emailAddress,
                action: _needsPassword
                    ? TextInputAction.next
                    : TextInputAction.done,
                remplissage: const [AutofillHints.email],
                erreur: _error,
                surChange: (_) => setState(() => _error = null),
                surEnvoi: _needsPassword ? null : (_) => _send(),
              ),
              if (_needsPassword) ...[
                const SizedBox(height: 14),
                NuitMotDePasse(
                  champKey: const Key('contact-email-password'),
                  nom: 'Mot de passe actuel',
                  controleur: _passwordController,
                  actif: !_sending,
                  action: TextInputAction.done,
                  erreur: _passwordError,
                  surChange: (_) => setState(() => _passwordError = null),
                  surEnvoi: (_) => _send(),
                ),
              ],
            ],
          ),
        ),
        bas: NuitDuo(
          NuitBouton.noir(
            'Annuler',
            onTap: _sending ? null : () => Navigator.pop(context),
          ),
          NuitBouton.rouge(
            _needsPassword ? 'Envoyer le lien' : 'Renvoyer le lien',
            occupe: _sending,
            onTap: _send,
          ),
        ),
      );

  Future<void> _send() async {
    final email = _email;
    final needsPassword = _needsPassword;
    String? error;
    if (!looksLikeEmail(email)) {
      error = 'Saisis une adresse e-mail valide.';
    } else if (email == widget.confirmedEmail?.toLowerCase()) {
      error = 'C’est déjà l’adresse de ton compte.';
    }
    final passwordError = needsPassword && _passwordController.text.isEmpty
        ? 'Saisis ton mot de passe actuel.'
        : null;
    if (error != null || passwordError != null) {
      setState(() {
        _error = error;
        _passwordError = error == null ? passwordError : null;
      });
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
      _passwordError = null;
    });
    try {
      await ref.read(accountEmailRepositoryProvider).requestConfirmation(
            email,
            currentPassword: needsPassword ? _passwordController.text : null,
          );
      if (!mounted) return;
      if (NouveauDesign.actif) return Navigator.pop(context, true);
      setState(() => _sent = true);
    } catch (error) {
      if (mounted) {
        // Les StateError de ce dépôt portent déjà un message en français ;
        // toute autre erreur (réseau, serveur) passe par la traduction au lieu
        // d'afficher son texte technique.
        final message =
            error is StateError ? error.message : humanizeError(error);
        setState(() {
          if (needsPassword) {
            _passwordError = message;
          } else {
            _error = message;
          }
        });
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = widget.confirmedEmail;
    if (NouveauDesign.actif) return _nuit(confirmed);
    return PfDialogue(
      scrollable: true,
      title: const Text('Adresse e-mail'),
      content: _sent
          ? const Text(
              'Un lien de confirmation vient d’être envoyé. Ouvre-le pour '
              'valider ton adresse : elle ne sera utilisable qu’ensuite.\n\n'
              'Rien reçu\u00A0? Regarde dans les courriers indésirables.',
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  confirmed != null
                      ? 'Adresse confirmée : $confirmed. Tu peux la '
                          'remplacer ; l’ancienne reste active jusqu’à la '
                          'confirmation de la nouvelle.'
                      : 'Ajoute une adresse pour pouvoir retrouver ton '
                          'compte si tu perds ton mot de passe. Un lien de '
                          'confirmation te sera envoyé.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: _needsPassword ? TextInputAction.next : null,
                  decoration: InputDecoration(
                    labelText: 'Adresse e-mail',
                    errorText: _error,
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: _needsPassword ? null : (_) => _send(),
                ),
                if (_needsPassword) ...[
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('contact-email-password'),
                    controller: _passwordController,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Mot de passe actuel',
                      errorText: _passwordError,
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ],
              ],
            ),
      actions: [
        if (_sent)
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Compris'),
          )
        else ...[
          TextButton(
            onPressed: _sending ? null : () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: _sending ? null : _send,
            child: Text(_sending ? 'Envoi…' : 'Envoyer le lien'),
          ),
        ],
      ],
    );
  }
}
