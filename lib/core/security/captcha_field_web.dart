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
  // Le conteneur vit directement dans la page (pas dans une vue Flutter) :
  // Flutter ne monte pas une vue de hauteur 0, et Cloudflare ne produit
  // aucun jeton dans un élément détaché de la page.
  late final web.HTMLDivElement _container = web.HTMLDivElement();
  JSAny? _widgetId;
  bool _failed = false;

  static const _hiddenStyle =
      'position:fixed;left:-9999px;top:0;width:0;height:0;overflow:hidden';
  static const _visibleStyle =
      'position:fixed;left:50%;bottom:24px;transform:translateX(-50%);'
      'z-index:2147483647';

  @override
  void initState() {
    super.initState();
    _container.setAttribute('style', _hiddenStyle);
    web.document.body!.append(_container);
    widget.controller.attach(_reset);
    unawaited(_render());
  }

  Future<void> _render() async {
    try {
      await _loadScript();
    } catch (_) {
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) return;
    final turnstile = globalContext['turnstile'] as JSObject;
    final options = JSObject()
      ..['sitekey'] = widget.siteKey.toJS
      ..['theme'] = 'dark'.toJS
      ..['size'] = 'compact'.toJS
      ..['appearance'] = 'interaction-only'.toJS
      ..['language'] = 'fr'.toJS
      ..['callback'] = ((JSString token) {
        if (mounted) widget.onToken(token.toDart);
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
        _container.setAttribute('style', _visibleStyle);
      }).toJS
      ..['after-interactive-callback'] = (() {
        _container.setAttribute('style', _hiddenStyle);
      }).toJS;
    _widgetId = turnstile.callMethod<JSAny?>(
      'render'.toJS,
      _container,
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
    _container.remove();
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
    if (_failed) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Text(
          'La vérification anti-robot n’a pas pu se terminer. Désactive ton '
          'bloqueur de publicités pour cette page, puis recharge-la.',
        ),
      );
    }
    // Invisible tant que le navigateur n'a rien à demander ; si une action
    // est demandée, la case s'affiche en bas de l'écran.
    return const SizedBox.shrink();
  }
}
