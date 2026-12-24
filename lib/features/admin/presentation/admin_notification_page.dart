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

  Future<void> _send(List<AdminProfileItem> recipients) async {
    final title = _titleController.text.trim();
    final body = _bodyController.text.trim();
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
            title: const Text('Envoyer la notification\u00A0?'),
            content: Text(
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
      if (targetedCount == 0) {
        _showMessage(
          selectedCount > 1
              ? 'Message ajouté à l’historique des $selectedCount personnes. '
                  'Aucune n’a activé les notifications sur son téléphone.'
              : 'Message ajouté à son historique. Cette personne n’a pas '
                  'activé les notifications sur son téléphone.',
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

    return UnsavedChangesGuard(
      hasChanges: () =>
          _titleController.text.trim().isNotEmpty ||
          _bodyController.text.trim().isNotEmpty,
      saving: _sending,
      confirm: (context) => confirmDiscardChanges(
        context,
        title: 'Quitter sans envoyer\u00A0?',
        message: 'Le message que tu as écrit sera perdu.',
      ),
      child: Scaffold(
        appBar: PfAppBar(title: const Text('Notification')),
        body: dashboard.when(
          loading: () => const Center(child: PfProgressIndicator()),
          error: (error, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(humanizeError(error), textAlign: TextAlign.center),
            ),
          ),
          data: (data) {
            // Seuls les comptes actifs peuvent recevoir une notification.
            final profiles = [
              for (final profile in data.profiles)
                if (profile.status == 'active') profile,
            ]..sort(
                // Même nom que celui affiché dans la liste.
                (a, b) => compareNames(
                  a.fullName.isEmpty ? a.displayName : a.fullName,
                  b.fullName.isEmpty ? b.displayName : b.fullName,
                ),
              );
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
                    surface: CalendarCardPalette.matchSurface('championnat'),
                    border: CalendarCardPalette.matchBorder('championnat'),
                    title: 'MESSAGE',
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _titleController,
                          enabled: !_sending,
                          maxLength: _titleMaxLength,
                          textCapitalization: TextCapitalization.sentences,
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
                          textCapitalization: TextCapitalization.sentences,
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
                    surface: CalendarCardPalette.matchSurface('championnat'),
                    border: CalendarCardPalette.matchBorder('championnat'),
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
                                  key: const Key('notification-select-all'),
                                  onPressed: _sending || profiles.isEmpty
                                      ? null
                                      : () => setState(() {
                                            _recipients
                                              ..clear()
                                              ..addAll(
                                                  profiles.map((p) => p.id));
                                          }),
                                  child: const WordSafeText('Tout le monde'),
                                )),
                            const SizedBox(width: 8),
                            Expanded(
                                flex: 2,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4),
                                  ),
                                  key: const Key('notification-select-admins'),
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
                                  key: const Key('notification-select-none'),
                                  onPressed: _sending || _recipients.isEmpty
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
