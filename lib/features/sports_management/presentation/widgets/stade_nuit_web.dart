import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:petit_filet/features/sports_management/presentation/widgets/stade_nuit_etat.dart';
import 'package:web/web.dart' as web;

export 'stade_nuit_etat.dart';

/// Le grand stade de nuit, dans une toile du navigateur.
class StadeNuit {
  StadeNuit._(this._toile, this._stade) : _nom = 'stade-nuit-${_n++}' {
    ui_web.platformViewRegistry.registerViewFactory(_nom, (int _) => _toile);
    vue = IgnorePointer(child: HtmlElementView(viewType: _nom));
  }

  static int _n = 0;
  static Future<bool>? _chargement;
  static web.HTMLImageElement? _herbe;

  final web.HTMLCanvasElement _toile;
  final JSObject _stade;
  final String _nom;
  bool _arrete = false;

  late final Widget vue;

  bool get vivant => !_arrete;

  /// Va chercher le dessin du stade et le grain d'herbe. Faux si l'un manque.
  static Future<bool> charge() => _chargement ??= () async {
        final fini = Completer<bool>();
        final script = web.HTMLScriptElement()
          ..src =
              ui_web.assetManager.getAssetUrl('assets/composition/stade.js');
        script
          ..onload = (() => fini.complete(true)).toJS
          ..onerror = (() => fini.complete(false)).toJS;
        web.document.head!.append(script);
        final herbe = web.HTMLImageElement()
          ..src = ui_web.assetManager
              .getAssetUrl('assets/composition/herbe_nuit.webp');
        _herbe = herbe;
        final ok = await fini.future;
        // Réseau coupé : on réessaiera à la prochaine vidéo.
        if (!ok) _chargement = null;
        return ok;
      }();

  /// Prépare le stade. Null si le téléphone le refuse.
  static StadeNuit? cree(StadeReglages r) {
    try {
      final ecran = math.min(2.0, web.window.devicePixelRatio);
      final toile = web.HTMLCanvasElement()
        ..width = (r.taille.width * ecran).round()
        ..height = (r.taille.height * ecran).round();
      toile.style
        ..width = '100%'
        ..height = '100%'
        ..display = 'block'
        ..pointerEvents = 'none';
      const l = StadeReglages.ecussonLarge, h = StadeReglages.ecussonHaut;
      final ecu = web.HTMLCanvasElement()
        ..width = l
        ..height = h;
      (ecu.getContext('2d')! as web.CanvasRenderingContext2D).putImageData(
        web.ImageData(
          Uint8ClampedList.fromList(r.ecusson).toJS,
          l,
          h.toJS,
        ),
        0,
        0,
      );
      String hexa(Color c) =>
          '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
      final o = JSObject()
        ..['w'] = r.taille.width.toJS
        ..['h'] = r.taille.height.toJS
        ..['c1'] = hexa(r.une).toJS
        ..['c2'] = hexa(r.deux).toJS
        ..['ecu'] = ecu
        ..['tuile'] = r.tuile.toJS
        ..['herbe'] = (() {
          final i = _herbe;
          return i != null && i.complete && i.naturalWidth > 0 ? i : null;
        }).toJS;
      final stade = globalContext
          .getProperty<JSObject>('PF'.toJS)
          .getProperty<JSObject>('stade'.toJS)
          .callMethod<JSObject?>('cree'.toJS, toile, o);
      return stade == null ? null : StadeNuit._(toile, stade);
    } catch (_) {
      return null;
    }
  }

  void dessine(StadeCamera c, StadeEtat e) {
    if (_arrete) return;
    final camera = JSObject()
      ..['x'] = c.x.toJS
      ..['y'] = c.y.toJS
      ..['th'] = c.th.toJS
      ..['p'] = c.p.toJS
      ..['s'] = c.s.toJS
      ..['cx'] = c.cx.toJS
      ..['cy'] = c.cy.toJS;
    final etat = JSObject();
    e.nombres.forEach((k, v) => etat[k] = v.toJS);
    JSFloat32Array liste(List<double> l) => Float32List.fromList(l).toJS;
    etat
      ..['lampes'] = liste(e.lampes)
      ..['ronds'] = liste(e.ronds)
      ..['faisceaux'] = liste(e.faisceaux);
    try {
      _stade.callMethod<JSAny?>('dessine'.toJS, camera, etat);
    } catch (_) {
      fin();
    }
  }

  /// Le téléphone peine : d'abord une image moins fine, puis un supporter sur
  /// deux.
  void allege() {
    if (!_arrete) _stade.callMethod<JSAny?>('allege'.toJS);
  }

  void fin() {
    if (_arrete) return;
    _arrete = true;
    try {
      _stade.callMethod<JSAny?>('fin'.toJS);
    } catch (_) {
      // Déjà rendu par le navigateur.
    }
  }
}
