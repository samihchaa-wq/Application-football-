import 'package:petit_filet/core/utils/app_formats.dart';
import 'package:petit_filet/features/players/presentation/photo_membre.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/widgets/pf_dialogue.dart';
import 'package:petit_filet/core/utils/app_errors.dart';
import 'package:petit_filet/core/utils/name_compare.dart';
import 'package:petit_filet/core/theme/calendar_card_palette.dart';
import 'package:petit_filet/core/widgets/pf_app_bar.dart';
import 'package:petit_filet/core/widgets/pf_bubble.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/unsaved_changes_guard.dart';
import 'package:petit_filet/core/widgets/word_safe_text.dart';
import 'package:petit_filet/features/admin/data/admin_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// L'admin écrit son propre message et choisit qui le reçoit.
class AdminNotificationPage extends ConsumerStatefulWidget {
  const AdminNotificationPage({super.key});

  @override
  ConsumerState<AdminNotificationPage> createState() =>
      _AdminNotificationPageState();
}

class _AdminNotificationPageState extends ConsumerState<AdminNotificationPage> {
  static const _titleMaxLength = 80;
  static const _bodyMaxLength = 300;

  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final Set<String> _recipients = {};
  final _searchController = TextEditingController();
  String _search = '';
  bool _sending = false;

  /// Nouveau design : l'erreur s'écrit à l'endroit concerné.
  bool _verifie = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  static String? _faute(String t, int max, String vide) => t.trim().isEmpty
      ? vide
      : t.length > max
          ? '$max lettres au plus.'
          : null;
  String? get _fauteTitre =>
      _faute(_titleController.text, _titleMaxLength, 'Écris un titre.');
  String? get _fauteTexte =>
      _faute(_bodyController.text, _bodyMaxLength, 'Écris un message.');

  /// La place qui reste ne s'affiche que quand elle manque.
  static String? _place(String t, int max) {
    final r = max - t.length;
    if (r > 20) return null;
    final n = AppFormats.counted(r.abs(), 'lettre');
    return r < 0 ? '$n en trop' : 'Encore $n';
  }

  static String _nom(AdminProfileItem p) =>
      p.fullName.isEmpty ? p.displayName : p.fullName;

  List<Widget> _nuit(
    List<AdminProfileItem> profiles,
    List<AdminProfileItem> shown,
  ) {
    bool memes(Iterable<AdminProfileItem> l) =>
        l.isNotEmpty &&
        l.length == _recipients.length &&
        l.every((p) => _recipients.contains(p.id));
    void prend(Iterable<AdminProfileItem> l) => setState(() {
          final ids = l.map((p) => p.id).toList();
          _recipients
            ..clear()
            ..addAll(ids);
        });
    final admins = profiles.where((p) => p.role == 'admin');
    final libre = !_sending && profiles.isNotEmpty;
    return [
      NuitBulle(
        titre: 'Message',
        interieur: NuitBulle.dans,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            NuitChamp(
              nom: 'Titre',
              controleur: _titleController,
              actif: !_sending,
              majuscules: TextCapitalization.sentences,
              surChange: (_) => setState(() {}),
              erreur: _verifie ? _fauteTitre : null,
              compte: _place(_titleController.text, _titleMaxLength),
            ),
            const SizedBox(height: 12),
            NuitChamp(
              nom: 'Message',
              controleur: _bodyController,
              actif: !_sending,
              lignes: 4,
              majuscules: TextCapitalization.sentences,
              surChange: (_) => setState(() {}),
              erreur: _verifie ? _fauteTexte : null,
              interligne: 23,
              compte: _place(_bodyController.text, _bodyMaxLength),
            ),
          ],
        ),
      ),
      NuitBulle(
        titre: 'Destinataires',
        droite: '${_recipients.length} sur ${profiles.length}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
              child: Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: NuitTuile(
                      key: const Key('notification-select-all'),
                      texte: 'Tout le monde',
                      choisi: memes(profiles),
                      onTap: libre ? () => prend(profiles) : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: NuitTuile(
                      key: const Key('notification-select-admins'),
                      texte: 'Admins',
                      choisi: memes(admins),
                      onTap: libre ? () => prend(admins) : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 3,
                    child: NuitTuile(
                      key: const Key('notification-select-none'),
                      texte: 'Aucun',
                      choisi: false,
                      onTap: _sending || _recipients.isEmpty
                          ? null
                          : () => setState(_recipients.clear),
                    ),
                  ),
                ],
              ),
            ),
            if (_verifie && _recipients.isEmpty)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
                  child: Text(
                    'Choisis au moins une personne.',
                    style: NuitTexte.petit.copyWith(color: NuitCouleurs.non),
                  ),
                ),
              ),
            if (profiles.length > 8)
              Padding(
                padding: NuitBulle.dans,
                child: NuitChamp(
                  champKey: const Key('notification-search'),
                  nom: 'Rechercher',
                  controleur: _searchController,
                  surChange: (v) => setState(() => _search = v.trim()),
                ),
              )
            else
              const SizedBox(height: 10),
            NuitLignes([
              if (shown.isEmpty)
                NuitLigne(
                  nom: profiles.isEmpty
                      ? 'Aucun compte actif.'
                      : 'Aucune personne trouvée.',
                ),
              for (final p in shown)
                NuitCoche(
                  avant: PhotoMembre(
                    profil: p.id,
                    nom: p.displayName,
                    taille: 44,
                  ),
                  texte: _nom(p),
                  dit: p.role == 'admin' ? 'Admin' : null,
                  marge: NuitMesures.marge,
                  valeur: _recipients.contains(p.id),
                  onChange: _sending
                      ? null
                      : (v) => setState(
                            () => v
                                ? _recipients.add(p.id)
                                : _recipients.remove(p.id),
                          ),
                ),
            ]),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
        child: Text(
          'Chacun la retrouve dans son historique. Le téléphone ne sonne que '
          'chez ceux qui ont activé les notifications.',
          style: NuitTexte.petit.enGris,
        ),
      ),
    ];
  }

  Future<void> _send(List<AdminProfileItem> recipients) async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
    if ((_fauteTitre != null || _fauteTexte != null || _recipients.isEmpty)) {
      setState(() => _verifie = true);
      return;
    }
    if (title.isEmpty || body.isEmpty) {
      _showMessage('Écris un titre et un message.');
      return;
    }
    if (_recipients.isEmpty) {
      _showMessage('Choisis au moins un destinataire.');
      return;
    }

    final names = [
      for (final profile in recipients)
        if (_recipients.contains(profile.id)) profile.displayName,
    ];
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => PfDialogue(
            scrollable: true,
            title: Text(
              'Envoyer à '
              '${AppFormats.counted(names.length, 'personne')}\u00A0?',
            ),
            content: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: NuitMesures.marge,
                    vertical: 12,
                  ),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: NuitCouleurs.sol,
                    borderRadius:
                        BorderRadius.circular(NuitMesures.rayonBouton),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: NuitTexte.texte.enDemi),
                      const SizedBox(height: 2),
                      Text(body, style: NuitTexte.texte),
                    ],
                  ),
                ),
                Text(
                  names.length == recipients.length
                      ? 'Tout le monde'
                      : names.join(', '),
                  style: NuitTexte.texte,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Annuler'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Envoyer'),
              ),
            ],
          ),
        ) ??
        false;
    if (!confirmed) return;

    setState(() => _sending = true);
    try {
      final selectedCount = _recipients.length;
      final targetedCount =
          await ref.read(adminRepositoryProvider).sendCustomNotification(
                title: title,
                body: body,
                profileIds: _recipients.toList(),
              );
      if (!mounted) return;
      final skippedCount = selectedCount - targetedCount;
      final envoye = AppFormats.counted(targetedCount, 'personne');
      if (targetedCount == 0) {
        _showMessage(
          selectedCount > 1
              ? 'Message ajouté à l’historique des $selectedCount personnes. '
                  'Aucune n’a activé les notifications sur son téléphone.'
              : 'Message ajouté à son historique. Cette personne n’a pas '
                  'activé les notifications sur son téléphone.',
        );
      } else {
        _showMessage(
          switch (skippedCount) {
            <= 0 => 'Envoyé à $envoye.',
            1 => 'Envoyé à $envoye. 1 personne n’a pas activé les '
                'notifications\u00A0: elle lira le message dans l’appli.',
            _ => 'Envoyé à $envoye. $skippedCount personnes n’ont pas activé '
                'les notifications\u00A0: elles liront le message dans '
                'l’appli.',
          },
        );
      }
      setState(() {
        _titleController.clear();
        _bodyController.clear();
        _recipients.clear();
        _verifie = false;
      });
    } catch (error) {
      if (mounted) _showMessage(humanizeError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref.watch(adminDashboardProvider);

    // Seuls les comptes actifs peuvent recevoir une notification.
    final profiles = [
      for (final profile
          in dashboard.valueOrNull?.profiles ?? const <AdminProfileItem>[])
        if (profile.status == 'active') profile,
    ]..sort((a, b) => compareNames(_nom(a), _nom(b)));
    final shown = _search.isEmpty
        ? profiles
        : [
            for (final profile in profiles)
              if (nameContains(
                '${profile.fullName} ${profile.displayName}',
                _search,
              ))
                profile,
          ];

    return UnsavedChangesGuard(
      hasChanges: () =>
          _titleController.text.trim().isNotEmpty ||
          _bodyController.text.trim().isNotEmpty,
      saving: _sending,
      confirm: (context) => confirmDiscardChanges(
        context,
        title: 'Quitter sans envoyer\u00A0?',
        message: 'Le message que tu as écrit sera perdu.',
        reste: 'Rester',
      ),
      child: NuitPage(
        titre: 'Notification',
        centre: !dashboard.hasValue,
        enfants: dashboard.when(
          skipLoadingOnRefresh: true,
          loading: () => [const PfDelayedReveal(child: NuitSeule.attend())],
          error: (error, _) => [
            NuitSeule(
              icone: NuitIcones.sansReseau,
              titre: 'Chargement impossible',
              texte: humanizeError(error),
              bouton: NuitBouton.noir(
                'Réessayer',
                onTap: () => ref.invalidate(adminDashboardProvider),
              ),
            ),
          ],
          data: (_) => _nuit(profiles, shown),
        ),
        bas: dashboard.hasValue
            ? NuitBouton.rouge(
                _recipients.isEmpty
                    ? 'Envoyer'
                    : 'Envoyer à '
                        '${AppFormats.counted(_recipients.length, 'personne')}',
                key: const Key('notification-send'),
                occupe: _sending,
                onTap: () => _send(profiles),
              )
            : null,
      ),
    );
  }
}
