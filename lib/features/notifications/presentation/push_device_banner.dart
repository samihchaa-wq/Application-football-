import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/push/home_screen_install.dart';
import 'package:petit_filet/core/push/push_client.dart';
import 'package:petit_filet/core/theme/app_theme.dart';
import 'package:petit_filet/core/widgets/close_window.dart';
import 'package:petit_filet/core/widgets/pf_status_banner.dart';
import 'package:petit_filet/features/preferences/data/push_subscriptions_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Le bandeau n'apparaît que sur l'Accueil, l'écran d'arrivée de l'appli, et
/// sur le Calendrier.
///
/// Posé au-dessus de tous les écrans, il mangeait environ 15 % de la hauteur
/// du téléphone sur chacun d'eux (une quinzaine d'écrans, chacun avec le même
/// message). Ailleurs, un point d'avertissement sur la cloche garde l'état
/// visible sans prendre de place (voir `NotificationInboxButton`).
bool pushBannerAllowedOn(String path) =>
    path == '/accueil' || path == '/matches';

/// Bandeau du haut de l'application quand cet appareil ne recevra pas les
/// notifications du club sans que le joueur l'ait choisi.
///
/// Sans lui, rien ne prévenait le joueur : il fallait ouvrir l'écran des
/// notifications pour voir la cloche grise, et un téléphone qui bloquait
/// l'affichage dans ses réglages gardait même une cloche verte.
class PushDeviceBanner extends ConsumerStatefulWidget {
  const PushDeviceBanner({super.key, this.navigatorContext});

  /// Contexte du navigateur de l'application. Le bandeau est posé au-dessus
  /// des écrans (constructeur de MaterialApp), donc sans navigateur parmi ses
  /// ancêtres : le guide d'installation s'ouvre dans celui des écrans.
  final BuildContext? Function()? navigatorContext;

  @override
  ConsumerState<PushDeviceBanner> createState() => _PushDeviceBannerState();
}

class _PushDeviceBannerState extends ConsumerState<PushDeviceBanner> {
  bool _busy = false;

  /// Replié par défaut : une seule ligne. Déplié, il prenait un quart de la
  /// hauteur d'un téléphone de 320 px de large.
  bool _expanded = false;

  void _say(String message) {
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _enable() async {
    setState(() => _busy = true);
    var enabled = false;
    try {
      enabled = await ref.read(pushSubscriptionsRepositoryProvider).enable();
    } catch (_) {
      enabled = false;
    }
    ref.invalidate(pushStatusProvider);
    if (!mounted) return;
    setState(() => _busy = false);
    _say(
      enabled
          ? 'Notifications activées sur cet appareil.'
          : 'Notifications bloquées sur ce téléphone : autorise-les dans '
              'ses réglages, puis réessaie.',
    );
  }

  Future<void> _recheck() async {
    ref.invalidate(pushStatusProvider);
    final alert = await ref.read(pushDeviceAlertProvider.future);
    if (!mounted || alert != PushDeviceAlert.blocked) return;
    _say(
      'Toujours bloquées : ouvre les réglages du téléphone, rubrique '
      'Notifications, et autorise l’application.',
    );
  }

  Future<void> _decline() async {
    await writePushOptOut(true);
    ref.invalidate(pushStatusProvider);
  }

  Future<void> _laterInstall() async {
    await writeInstallHintDismissed(true);
    ref.invalidate(pushDeviceAlertProvider);
  }

  @override
  Widget build(BuildContext context) {
    final alert = ref.watch(pushDeviceAlertProvider).valueOrNull;
    if (alert == null || alert == PushDeviceAlert.none) {
      return const SizedBox.shrink();
    }
    // Écran peu haut (téléphone couché) : pas de bandeau, il couvrirait le
    // tiers de l'écran ; le point d'avertissement de la cloche reste.
    if (MediaQuery.sizeOf(context).height < 500) return const SizedBox.shrink();
    if (alert == PushDeviceAlert.needsInstall) {
      return _InstallBanner(
        onHowTo: () => showHomeScreenInstallGuide(
          widget.navigatorContext?.call() ?? context,
        ),
        onLater: _laterInstall,
      );
    }

    final blocked = alert == PushDeviceAlert.blocked;
    final title =
        blocked ? 'Notifications bloquées' : 'Notifications désactivées';
    final primary = TextButton(
      onPressed: _busy ? null : (blocked ? _recheck : _enable),
      child: Text(blocked ? 'J’ai autorisé' : 'Activer'),
    );
    final toggle = IconButton(
      key: const Key('push-banner-toggle'),
      // Pas d'infobulle : posé au-dessus des écrans, le bandeau n'a pas de
      // calque où l'afficher, et la survoler à la souris cassait l'affichage.
      visualDensity: VisualDensity.compact,
      onPressed: () => setState(() => _expanded = !_expanded),
      icon: Icon(
        _expanded ? Icons.expand_less : Icons.expand_more,
        semanticLabel: _expanded ? 'Replier' : 'Plus de détails',
      ),
    );

    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          child: _expanded
              ? PfStatusBanner(
                  title: title,
                  message: blocked
                      // « appareil » : il s'affiche aussi sur ordinateur.
                      ? 'Autorise-les dans les réglages de cet appareil.'
                      : 'Active-les pour être prévenu des convocations.',
                  tone: PfStatusTone.warning,
                  compact: true,
                  action: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      primary,
                      TextButton(
                        onPressed: _busy ? null : _decline,
                        child: const Text('Non merci'),
                      ),
                      toggle,
                    ],
                  ),
                )
              : _CollapsedWarning(
                  title: title,
                  action: primary,
                  toggle: toggle,
                ),
        ),
      ),
    );
  }
}

/// Bandeau replié : icône, titre et action principale sur une seule ligne.
/// Le titre s'abrège plutôt que de passer à la ligne sur un écran étroit.
class _CollapsedWarning extends StatelessWidget {
  const _CollapsedWarning({
    required this.title,
    required this.action,
    required this.toggle,
  });

  final String title;
  final Widget action;
  final Widget toggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            AppTheme.warning.withValues(alpha: .06),
            AppTheme.surface,
          ),
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          border: Border.all(color: Colors.white.withValues(alpha: .09)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppTheme.radiusMd),
          child: Row(
            children: [
              // Liseré de couleur, comme le bandeau déplié.
              const ColoredBox(
                color: AppTheme.warning,
                child: SizedBox(width: 4, height: 40),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              action,
              toggle,
            ],
          ),
        ),
      ),
    );
  }
}

/// Conseil affiché sur iPhone et iPad quand l'application est ouverte dans
/// Safari : sans ajout à l'écran d'accueil, aucune notification n'arrive.
class _InstallBanner extends StatelessWidget {
  const _InstallBanner({required this.onHowTo, required this.onLater});

  final VoidCallback onHowTo;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: PfStatusBanner(
            title: 'Installe l’appli pour être prévenu',
            message: 'Sur iPhone, les notifications du club n’arrivent que si '
                'l’appli est sur l’écran d’accueil.',
            tone: PfStatusTone.info,
            compact: true,
            action: Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  key: const Key('install-guide-open'),
                  onPressed: onHowTo,
                  child: const Text('Comment faire'),
                ),
                TextButton(
                  key: const Key('install-guide-later'),
                  onPressed: onLater,
                  child: const Text('Plus tard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Comment installer l'application sur un téléphone, pour iPhone et pour
/// Android. Le téléphone utilisé est choisi d'office ; l'autre reste à un
/// geste (pour aider un coéquipier, ou si la détection se trompe).
Future<void> showHomeScreenInstallGuide(
  BuildContext context, {
  InstallPlatform? platform,
}) {
  final detected = platform ?? pushInstallPlatform();
  if (NouveauDesign.actif) {
    return nuitFeuilleLibre<void>(
      context,
      contenu: (_) => _InstallGuideSheet(
        initial: detected == InstallPlatform.android
            ? InstallPlatform.android
            : InstallPlatform.iphone,
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _InstallGuideSheet(
      initial: detected == InstallPlatform.android
          ? InstallPlatform.android
          : InstallPlatform.iphone,
    ),
  );
}

class _InstallGuideSheet extends StatefulWidget {
  const _InstallGuideSheet({required this.initial});

  final InstallPlatform initial;

  @override
  State<_InstallGuideSheet> createState() => _InstallGuideSheetState();
}

class _InstallGuideSheetState extends State<_InstallGuideSheet> {
  late InstallPlatform _platform = widget.initial;

  Future<void> _installNow() async {
    final outcome = await pushPromptInstall();
    if (!mounted) return;
    if (outcome == 'accepted') closeWindow(context);
  }

  Widget _nuit(List<String> gestes, bool installe) {
    final compris = Navigator.of(context).pop;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Installer l’appli sur ton téléphone',
            style: NuitTexte.grand,
          ),
        ),
        const SizedBox(height: 14),
        NuitOnglets<InstallPlatform>(
          key: const Key('install-guide-platform'),
          nom: 'Ton téléphone',
          dedans: true,
          choix: const [
            (InstallPlatform.iphone, 'iPhone'),
            (InstallPlatform.android, 'Android'),
          ],
          valeur: _platform,
          onChange: (v) => setState(() => _platform = v),
        ),
        const SizedBox(height: 4),
        for (final (i, geste) in gestes.indexed)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: MediaQuery.textScalerOf(context).scale(28),
                  height: MediaQuery.textScalerOf(context).scale(28),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: NuitCouleurs.sol,
                    shape: BoxShape.circle,
                  ),
                  child: Text('${i + 1}', style: NuitTexte.texte.enDemi),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(geste, style: NuitTexte.texte),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        if (installe) ...[
          NuitBouton.rouge(
            'Installer maintenant',
            key: const Key('install-guide-now'),
            onTap: _installNow,
          ),
          const SizedBox(height: 8),
          NuitBouton.noir('J’ai compris', onTap: compris),
        ] else
          NuitBouton.rouge('J’ai compris', onTap: compris),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final android = _platform == InstallPlatform.android;
    final canPrompt = android && pushCanPromptInstall();

    final gestes = android
        ? [
            'Dans Chrome, touche le menu ⋮ en haut à droite.',
            'Choisis «\u00a0Installer l’application\u00a0» (ou «\u00a0Ajouter '
                'à l’écran d’accueil\u00a0»), puis confirme.',
            'Ouvre l’appli depuis sa nouvelle icône, puis accepte les '
                'notifications.',
          ]
        : [
            'Dans Safari, touche le bouton Partager, en bas de l’écran.',
            'Fais défiler et choisis «\u00a0Sur l’écran d’accueil\u00a0», '
                'puis «\u00a0Ajouter\u00a0».',
            'Ouvre l’appli depuis sa nouvelle icône, puis accepte les '
                'notifications.',
          ];

    if (NouveauDesign.actif) return _nuit(gestes, canPrompt);

    Widget step(int number, String text) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Text(
                '$number',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: theme.textTheme.bodyLarge)),
          ],
        ),
      );
    }

    final steps = [
      for (final (i, g) in gestes.indexed) step(i + 1, g),
    ];

    // Défilable : sur un petit téléphone (ou avec un grand texte), les trois
    // gestes et les boutons dépassent la hauteur de la feuille.
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Installer l’appli sur ton téléphone',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<InstallPlatform>(
                key: const Key('install-guide-platform'),
                segments: const [
                  ButtonSegment(
                    value: InstallPlatform.iphone,
                    label: Text('iPhone'),
                  ),
                  ButtonSegment(
                    value: InstallPlatform.android,
                    label: Text('Android'),
                  ),
                ],
                selected: {_platform},
                onSelectionChanged: (value) =>
                    setState(() => _platform = value.first),
              ),
            ),
            const SizedBox(height: 10),
            const SizedBox(height: 8),
            ...steps,
            const SizedBox(height: 12),
            if (canPrompt) ...[
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('install-guide-now'),
                  onPressed: _installNow,
                  child: const Text('Installer maintenant'),
                ),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: canPrompt
                  ? OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('J’ai compris'),
                    )
                  : FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('J’ai compris'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
