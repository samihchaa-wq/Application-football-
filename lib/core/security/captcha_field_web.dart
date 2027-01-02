import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:petit_filet/core/security/captcha_controller.dart';
import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

const _scriptUrl =
    'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';

Future<void>? _scriptLoading;

/// Charge le script de Cloudflare une seule fois par ouverture de l'appli.
Future<void> _loadScript() {
  return _scriptLoading ??= () {
    final done = Completer<void>();
    if (globalContext.has('turnstile')) {
      done.complete();
    } else {
      final script = web.HTMLScriptElement()
        ..src = _scriptUrl
        ..async = true;
      script.onload = ((web.Event _) => done.complete()).toJS;
      script.onerror = ((web.Event _) {
        if (!done.isCompleted) done.completeError('script anti-robot bloqué');
      }).toJS;
      web.document.head!.append(script);
    }
    return done.future;
  }()
    ..catchError((_) {
      // Un échec (réseau, bloqueur de publicités) ne doit pas rester mémorisé.
      _scriptLoading = null;
    });
}

/// Vérification anti-robot Cloudflare Turnstile.
///
/// Mode « interaction seulement » : dans la plupart des cas, le navigateur
/// prouve tout seul que la personne est réelle et rien ne s'affiche. Si une
/// action est demandée, la case apparaît (version compacte : le formulaire est
/// étroit sur un petit téléphone).
///
/// [onToken] reçoit le jeton à envoyer au serveur, ou `null` quand il n'est
/// plus valable (expiré, erreur).
class CaptchaField extends StatefulWidget {
  const CaptchaField({
    super.key,
    required this.siteKey,
    required this.onToken,
    required this.controller,
  });

  final String siteKey;
  final ValueChanged<String?> onToken;
  final CaptchaController controller;

  @override
  State<CaptchaField> createState() => _CaptchaFieldState();
}

class _CaptchaFieldState extends State<CaptchaField> {
  JSAny? _widgetId;
  bool _interactive = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    widget.controller.attach(_reset);
  }

  void _showChallenge(bool visible) {
    if (!mounted || _interactive == visible) return;
    setState(() => _interactive = visible);
    if (!visible) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _interactive) {
        unawaited(Scrollable.ensureVisible(context, alignment: .5));
      }
    });
  }

  Future<void> _render(web.HTMLDivElement container) async {
    try {
      await _loadScript();
      // Flutter crée la vue avant de l’attacher. Turnstile exige un élément
      // déjà présent dans le document lors de l’appel à render.
      for (var i = 0; mounted && !container.isConnected && i < 120; i++) {
        await WidgetsBinding.instance.endOfFrame;
      }
      if (!mounted) return;
      if (!container.isConnected) throw StateError('Vue absente');
      _start(container);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _start(web.HTMLDivElement container) {
    final turnstile = globalContext['turnstile'] as JSObject;
    final options = JSObject()
      ..['sitekey'] = widget.siteKey.toJS
      ..['theme'] = 'dark'.toJS
      ..['size'] = 'compact'.toJS
      ..['appearance'] = 'interaction-only'.toJS
      ..['language'] = 'fr'.toJS
      ..['callback'] = ((JSString token) {
        if (!mounted) return;
        _showChallenge(false);
        if (_failed) setState(() => _failed = false);
        widget.onToken(token.toDart);
      }).toJS
      ..['expired-callback'] = (() {
        if (mounted) widget.onToken(null);
      }).toJS
      ..['error-callback'] = ((JSAny? _) {
        if (!mounted) return;
        widget.onToken(null);
        // Sans ce message, la personne attendrait une vérification qui ne
        // viendra jamais.
        setState(() => _failed = true);
      }).toJS
      ..['before-interactive-callback'] = (() {
        _showChallenge(true);
      }).toJS
      ..['after-interactive-callback'] = (() {
        _showChallenge(false);
      }).toJS;
    _widgetId = turnstile.callMethod<JSAny?>(
      'render'.toJS,
      container,
      options,
    );
  }

  void _reset() {
    final id = _widgetId;
    if (id == null || !globalContext.has('turnstile')) return;
    widget.onToken(null);
    (globalContext['turnstile'] as JSObject).callMethod<JSAny?>(
      'reset'.toJS,
      id,
    );
  }

  @override
  void dispose() {
    widget.controller.attach(null);
    final id = _widgetId;
    if (id != null && globalContext.has('turnstile')) {
      (globalContext['turnstile'] as JSObject).callMethod<JSAny?>(
        'remove'.toJS,
        id,
      );
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Garder le même élément, même avant le défi. Une hauteur nulle
    // empêcherait Flutter de monter la vue et donc de recevoir le jeton.
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 150,
          height: _interactive ? 140 : 1,
          child: HtmlElementView.fromTagName(
            tagName: 'div',
            onElementCreated: (element) {
              final div = element as web.HTMLDivElement;
              div.style.overflow = 'hidden';
              unawaited(_render(div));
            },
          ),
        ),
        if (_failed)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            child: Text(
              'La vérification anti-robot n’a pas pu se terminer. '
              'Vérifie ta connexion et recharge la page.',
            ),
          ),
      ],
    );
  }
}
