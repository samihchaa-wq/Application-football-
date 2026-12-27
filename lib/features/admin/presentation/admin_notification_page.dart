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
    if (NouveauDesign.actif &&
        (_fauteTitre != null || _fauteTexte != null || _recipients.isEmpty)) {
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
              NouveauDesign.actif
                  ? 'Envoyer à '
                      '${AppFormats.counted(names.length, 'personne')}\u00A0?'
                  : 'Envoyer la notification\u00A0?',
            ),
            content: NouveauDesign.actif
                ? Column(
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
                  )
                : Text(
                    '«\u00A0$title\u00A0»\n\n$body\n\n'
                    'Destinataires (${names.length}) : ${names.join(', ')}',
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
      } else if (NouveauDesign.actif) {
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
      } else if (skippedCount > 0) {
        _showMessage(
          'Envoi lancé pour $targetedCount '
          '${targetedCount > 1 ? 'personnes' : 'personne'}. '
          '$skippedCount ${skippedCount > 1 ? 'personnes n’ont' : 'personne n’a'} '
          'pas activé les notifications.',
        );
      } else {
        _showMessage(
          targetedCount == 1
              ? 'Envoi lancé pour 1 personne.'
              : 'Envoi lancé pour $targetedCount personnes.',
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
        reste: NouveauDesign.actif ? 'Rester' : 'Continuer la saisie',
      ),
      child: NouveauDesign.actif
          ? NuitPage(
              titre: 'Notification',
              centre: !dashboard.hasValue,
              enfants: dashboard.when(
                skipLoadingOnRefresh: true,
                loading: () =>
                    [const PfDelayedReveal(child: NuitSeule.attend())],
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
            )
          : Scaffold(
              appBar: PfAppBar(title: const Text('Notification')),
              body: dashboard.when(
                loading: () => const Center(child: PfProgressIndicator()),
                error: (error, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child:
                        Text(humanizeError(error), textAlign: TextAlign.center),
                  ),
                ),
                data: (data) {
                  // Un ListView recycle les enfants sortis du viewport : le champ
                  // Message multi-ligne perdait son contenu s'il était démonté alors
                  // qu'il avait le focus. Les enfants sont peu nombreux, un
                  // SingleChildScrollView les garde tous montés.
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        PfBubble(
                          surface:
                              CalendarCardPalette.matchSurface('championnat'),
                          border:
                              CalendarCardPalette.matchBorder('championnat'),
                          title: 'MESSAGE',
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              TextField(
                                controller: _titleController,
                                enabled: !_sending,
                                maxLength: _titleMaxLength,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  labelText: 'Titre',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _bodyController,
                                enabled: !_sending,
                                maxLength: _bodyMaxLength,
                                maxLines: 4,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                decoration: const InputDecoration(
                                  labelText: 'Message',
                                  border: OutlineInputBorder(),
                                  alignLabelWithHint: true,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        PfBubble(
                          surface:
                              CalendarCardPalette.matchSurface('championnat'),
                          border:
                              CalendarCardPalette.matchBorder('championnat'),
                          title: 'DESTINATAIRES (${_recipients.length})',
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                      flex: 3,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 4),
                                        ),
                                        key: const Key(
                                            'notification-select-all'),
                                        onPressed: _sending || profiles.isEmpty
                                            ? null
                                            : () => setState(() {
                                                  _recipients
                                                    ..clear()
                                                    ..addAll(profiles
                                                        .map((p) => p.id));
                                                }),
                                        child:
                                            const WordSafeText('Tout le monde'),
                                      )),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      flex: 2,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 4),
                                        ),
                                        key: const Key(
                                            'notification-select-admins'),
                                        onPressed: _sending || profiles.isEmpty
                                            ? null
                                            : () => setState(() {
                                                  _recipients
                                                    ..clear()
                                                    ..addAll(
                                                      profiles
                                                          .where((p) =>
                                                              p.role == 'admin')
                                                          .map((p) => p.id),
                                                    );
                                                }),
                                        child: const WordSafeText('Admins'),
                                      )),
                                  const SizedBox(width: 8),
                                  Expanded(
                                      flex: 2,
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 4),
                                        ),
                                        key: const Key(
                                            'notification-select-none'),
                                        onPressed: _sending ||
                                                _recipients.isEmpty
                                            ? null
                                            : () => setState(_recipients.clear),
                                        child: const WordSafeText('Aucun'),
                                      )),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (profiles.length > 8)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: TextField(
                                    key: const Key('notification-search'),
                                    controller: _searchController,
                                    onChanged: (value) =>
                                        setState(() => _search = value.trim()),
                                    decoration: const InputDecoration(
                                      labelText: 'Rechercher',
                                      isDense: true,
                                    ),
                                  ),
                                ),
                              if (profiles.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Text('Aucun compte actif.'),
                                )
                              else
                                for (final profile in shown)
                                  CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    value: _recipients.contains(profile.id),
                                    onChanged: _sending
                                        ? null
                                        : (checked) => setState(() {
                                              if (checked == true) {
                                                _recipients.add(profile.id);
                                              } else {
                                                _recipients.remove(profile.id);
                                              }
                                            }),
                                    title: Text(profile.fullName.isEmpty
                                        ? profile.displayName
                                        : profile.fullName),
                                  ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        FilledButton(
                          key: const Key('notification-send'),
                          onPressed: _sending ? null : () => _send(profiles),
                          child: _sending
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: PfProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Envoyer'),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Chaque destinataire la retrouvera dans son historique. Sur '
                          'le téléphone, seules les personnes ayant autorisé les '
                          'notifications la recevront.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
    );
  }
}
