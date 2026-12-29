import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/club/kit_photos.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/club/data/club_repository.dart';
import 'package:petit_filet/features/players/data/kit_photos_repository.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/security/password_policy.dart';
import 'package:petit_filet/core/utils/name_validation.dart';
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
import 'package:petit_filet/features/sports_management/presentation/widgets/player_avatar.dart';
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
  bool _envoiePhoto = false;
  String? _phoneError;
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
      child: _nuit(),
    );
  }

  void _redessine(VoidCallback change) => setState(change);

  /// Choisir, cadrer, envoyer. [kit] : le maillot de cette photo ; null pour
  /// la photo habituelle, celle du maillot par défaut.
  Future<void> _changePhoto({ClubKit? kit}) async {
    final file = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    final photo = await cropProfilePhoto(
      context,
      bytes,
      isGoalkeeper:
          ref.read(authControllerProvider).profile?.isGoalkeeper ?? false,
    );
    if (photo == null || !mounted) return;
    setState(() => _envoiePhoto = true);
    final boite = ProviderScope.containerOf(context, listen: false);
    String? erreur;
    final avant = ref.read(authControllerProvider).profile?.photoUrl;
    final depot = boite.read(kitPhotosRepositoryProvider);
    try {
      if (kit != null) {
        await depot.upload(
          photoUrl: avant!,
          slot: kit.slot,
          bytes: photo.bytes,
          mode: photo.mode,
        );
      } else {
        await boite.read(authControllerProvider.notifier).uploadPhoto(
              bytes: photo.bytes,
              fileExt: 'png',
              mode: photo.mode,
            );
        erreur = boite.read(authControllerProvider).error;
        final premier = KitPhotos.defaultKit.slot;
        // Un ancien deuxième maillot passé premier : sa photo à lui cacherait
        // la nouvelle.
        if (erreur == null && KitPhotos.specific(avant, premier) != null) {
          await depot.remove(photoUrl: avant!, slot: premier);
        }
      }
    } catch (error, stack) {
      AppLogger.error('profile.kit_photo', error, stack);
      erreur = 'La photo n’a pas pu être enregistrée.';
    }
    boite.invalidate(kitPhotosProvider);
    if (!mounted) return;
    setState(() => _envoiePhoto = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(erreur ?? 'Photo enregistrée.')),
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

  Future<void> _editEmail(BuildContext context, AuthProfile? profile) async {
    final envoye = await nuitFenetre<bool>(
      context,
      (_) => ContactEmailDialog(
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
    final changed = await nuitFenetre<bool>(
      context,
      (_) => const ChangePasswordDialog(),
    );
    // Sans ce retour, un changement réussi ne se distinguait pas d'un refus.
    if (changed != true || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Mot de passe modifié.')),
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

  /// L'erreur se lit sous le champ concerné.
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
    return NuitCorps(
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
      child: _nuit(),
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

  Widget _nuit(String? confirme) => NuitCorps(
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
              if (_needsPassword)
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
      return Navigator.pop(context, true);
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
    return _nuit(confirmed);
  }
}
