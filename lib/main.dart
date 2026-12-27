import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:petit_filet/app/app.dart';
import 'package:petit_filet/app/router/initial_app_location.dart';
import 'package:petit_filet/core/config/app_config.dart';
import 'package:petit_filet/core/l10n/french_localizations.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/network/failed_reads_observer.dart';
import 'package:petit_filet/core/network/request_burst_guard.dart';
import 'package:petit_filet/core/storage/profile_photo_urls.dart';
import 'package:petit_filet/core/utils/image_redraw.dart';
import 'package:petit_filet/core/widgets/pf_animated_crest.dart';
import 'package:petit_filet/core/widgets/pf_background.dart';
import 'package:petit_filet/core/widgets/pf_loader.dart';
import 'package:petit_filet/core/widgets/incident_error_view.dart';
import 'package:petit_filet/features/club/data/club_identity_cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    redrawAfterNewImages();
    // Le MaterialApp de bootstrap peut normaliser le hash avant que GoRouter
    // ne soit créé. Capturer la destination demandée ici préserve un deep-link
    // ouvert à froid pendant toute l'initialisation Supabase.
    captureInitialAppLocation();

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      AppLogger.error('flutter.framework', details.exception, details.stack);
    };
    PlatformDispatcher.instance.onError = (error, stackTrace) {
      AppLogger.error('flutter.platform', error, stackTrace);
      return true;
    };
    ErrorWidget.builder = (details) {
      final reference = AppLogger.error(
        'flutter.render',
        details.exception,
        details.stack,
      );
      return IncidentErrorView(
        title: 'Une erreur est survenue',
        message:
            'Cette partie de l’application est momentanément indisponible.',
        incidentReference: reference,
      );
    };

    runApp(
      BootstrapApp(
        prepare: _prepare,
        app: ProviderScope(
          observers: [FailedReadsObserver()],
          child: const PetitFiletApp(),
        ),
      ),
    );
  }, (error, stackTrace) => AppLogger.error('flutter.zone', error, stackTrace));
}

/// Rend les références d'incident réellement retrouvables.
///
/// La RPC ne reçoit que l'opération, le type d'erreur, la version et la
/// référence — jamais le message de l'erreur. L'envoi est délibérément
/// « au mieux » : un échec ne doit ni remonter à l'utilisateur, ni relancer le
/// gestionnaire d'erreurs global.
void _installIncidentSink() {
  AppLogger.sink = (incident) {
    unawaited(
      Supabase.instance.client.rpc(
        'log_client_incident',
        params: {
          'p_reference': incident.reference,
          'p_operation': incident.operation,
          'p_error_type': incident.errorType,
          'p_app_version': incident.appVersion,
        },
      ).catchError((Object _) => null),
    );
  };
}

/// Ce qu'il faut avant d'afficher l'appli : la connexion au serveur et la
/// session de la personne, puis l'habillage de son club.
Future<void> _prepare() async {
  AppConfig.validate();
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseAnonKey,
    // Garde-fou : une requête identique répétée en boucle est espacée et
    // signalée au lieu de consommer le quota Supabase en silence.
    httpClient: RequestBurstGuard(
      http.Client(),
      onBurst: (endpoint) => AppLogger.error(
        'network.request_burst.$endpoint',
        StateError('Requête répétée en boucle'),
      ),
    ),
  ).timeout(const Duration(seconds: 20));
  _installIncidentSink();
  // Habillage du club relu avant le premier rendu : pas de passage par les
  // couleurs par défaut.
  await ClubIdentityCache.restore(
    Supabase.instance.client.auth.currentUser?.id,
  );
  // Les URLs signées des photos déjà vues sont relues du disque pendant
  // l'amorçage : les avatars s'affichent alors sans attente réseau.
  unawaited(ProfilePhotoUrlCache.instance.warmUp());
}

/// Prépare l'appli, puis l'affiche ; ou dit pourquoi elle ne démarre pas.
@visibleForTesting
class BootstrapApp extends StatefulWidget {
  const BootstrapApp({super.key, required this.prepare, required this.app});

  final Future<void> Function() prepare;
  final Widget app;

  @override
  State<BootstrapApp> createState() => _BootstrapAppState();
}

class _BootstrapAppState extends State<BootstrapApp> {
  late Future<void> _initialization;
  String? _incidentReference;
  bool _retrying = false;

  @override
  void initState() {
    super.initState();
    // Le logo de la page reste à l'écran pendant la préparation. Une première
    // appli dessinée juste dessous, avec le même logo, retardait la vraie.
    WidgetsBinding.instance.deferFirstFrame();
    _initialization =
        _initialize().whenComplete(WidgetsBinding.instance.allowFirstFrame);
  }

  Future<void> _initialize() async {
    try {
      await widget.prepare();
    } catch (error, stackTrace) {
      _incidentReference = AppLogger.error(
        'bootstrap.supabase',
        error,
        stackTrace,
      );
      rethrow;
    }
  }

  void _retry() {
    setState(() {
      _retrying = true;
      _incidentReference = null;
      _initialization = _initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Le FutureBuilder est volontairement *au-dessus* de tout MaterialApp :
    // l'amorçage et l'application rendent chacun le leur, jamais l'un dans
    // l'autre. Deux MaterialApp imbriqués donnaient deux Navigator, et le
    // WidgetsApp externe levait une exception à chaque changement de hash
    // (Retour, Suivant, restauration PWA) en tombant sur `onUnknownRoute` nul.
    return FutureBuilder<void>(
      future: _initialization,
      builder: (context, snapshot) {
        final ready = snapshot.connectionState == ConnectionState.done;
        if (ready && !snapshot.hasError) return widget.app;
        if (!ready && !_retrying) return const SizedBox.shrink();
        return _BootstrapShell(
          home: ready
              ? IncidentErrorView(
                  title: 'Impossible de démarrer l’application',
                  message: bootstrapErrorMessage(snapshot.error),
                  incidentReference:
                      _incidentReference ?? AppLogger.createIncidentReference(),
                  onRetry: _retry,
                )
              : const _BootstrapSplash(),
        );
      },
    );
  }
}

/// Un navigateur réglé pour refuser tous les cookies refuse aussi sa mémoire à
/// l'appli : réessayer ne sert à rien, il faut dire quoi changer.
@visibleForTesting
String bootstrapErrorMessage(Object? error) =>
    '$error'.contains('SecurityError')
        ? 'Ton navigateur bloque les cookies de ce site. Autorise-les dans ses '
            'réglages, puis réessaie.'
        : 'La configuration ou le service est momentanément '
            'indisponible. Réessaie dans un instant.';

/// Coquille minimale de l'amorçage : le seul MaterialApp affiché tant que
/// Supabase n'est pas initialisé.
class _BootstrapShell extends StatelessWidget {
  const _BootstrapShell({required this.home});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('fr', 'FR'),
      supportedLocales: const [Locale('fr', 'FR')],
      localizationsDelegates: frenchLocalizationsDelegates,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.transparent,
      ),
      builder: (context, child) => PfBackground(
        child: child ?? const SizedBox.shrink(),
      ),
      home: home,
    );
  }
}

class _BootstrapSplash extends StatelessWidget {
  const _BootstrapSplash();

  @override
  Widget build(BuildContext context) {
    // Sur les écrans très étroits, l'écusson doit rester dans la page une fois
    // les marges retirées.
    final crestWidth = math
        .min(240.0, MediaQuery.sizeOf(context).width - 64)
        .clamp(120.0, 240.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PfAnimatedCrest(width: crestWidth.toDouble()),
                const SizedBox(height: 28),
                const PfStartupProgressBar(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
