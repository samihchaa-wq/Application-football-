import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/pelouse/pelouse_js.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_etat.dart';
import 'package:petit_filet/features/home/presentation/pelouse/pelouse_simple.dart';
import 'package:web/web.dart' as web;

class Pelouse extends StatefulWidget {
  const Pelouse({
    required this.etat,
    required this.zone,
    required this.hauteur,
    required this.controleur,
    super.key,
  });

  final PelouseEtat etat;
  final Rect zone;
  final double hauteur;
  final PelouseControleur controleur;

  @override
  State<Pelouse> createState() => _PelouseState();
}

class _PelouseState extends State<Pelouse> {
  web.HTMLElement? _hote;
  JSObject? _pont;
  String? _envoye;

  /// L'appareil refuse le dessin, ou les fichiers n'arrivent pas.
  bool _simple = false;

  Future<void> _creee(Object element) async {
    final hote = _hote = element as web.HTMLElement;
    // Posés tout de suite : un toucher traverse jusqu'à l'appli.
    hote.style
      ..pointerEvents = 'none'
      ..backgroundColor = '#277539';
    try {
      await PelouseJs.charge(PelouseJs.scene);
      if (!mounted) return;
      _pont = PelouseJs.objet('PFPelouse');
      _envoie();
    } catch (error, trace) {
      AppLogger.error('home.pelouse', error, trace);
      if (mounted) setState(() => _simple = true);
    }
  }

  void _envoie() {
    final pont = _pont;
    final hote = _hote;
    final zone = widget.zone;
    if (pont == null || hote == null || zone.isEmpty) return;
    final json = jsonEncode({
      ...widget.etat.toJson(),
      'w': zone.width,
      'h': widget.hauteur,
      'zone': [zone.top, zone.height],
    });
    if (json == _envoye) return;
    if (_envoye == null) {
      pont.callMethodVarArgs('monter'.toJS, [
        hote,
        json.toJS,
        ((JSAny? _) {
          if (mounted) setState(() => _simple = true);
        }).toJS,
      ]);
    } else {
      pont.callMethodVarArgs('etat'.toJS, [hote, json.toJS]);
    }
    _envoye = json;
  }

  bool _touche(Offset p) {
    final pont = _pont;
    final hote = _hote;
    if (pont == null || hote == null || _simple) return false;
    return pont.callMethodVarArgs<JSBoolean>(
      'touche'.toJS,
      [hote, p.dx.toJS, p.dy.toJS],
    ).toDart;
  }

  String? _joueur(Offset p) {
    final pont = _pont;
    final hote = _hote;
    if (pont == null || hote == null || _simple) return null;
    return pont.callMethodVarArgs<JSString?>(
      'joueur'.toJS,
      [hote, p.dx.toJS, p.dy.toJS],
    )?.toDart;
  }

  List<MotPeint> _date() {
    final pont = _pont;
    final hote = _hote;
    if (pont == null || hote == null || _simple) return const [];
    final json = pont.callMethodVarArgs<JSString?>('date'.toJS, [hote])?.toDart;
    return [
      if (json != null)
        for (final m
            in (jsonDecode(json) as List<dynamic>).cast<Map<String, dynamic>>())
          (
            mot: m['mot'] as String,
            milieu: Offset(
              (m['x'] as num).toDouble(),
              (m['y'] as num).toDouble(),
            ),
            taille: (m['t'] as num).toDouble(),
          ),
    ];
  }

  void _fige({required bool oui, required bool sansDate}) {
    final hote = _hote;
    if (hote == null || _simple) return;
    _pont?.callMethodVarArgs('fige'.toJS, [hote, oui.toJS, sansDate.toJS]);
  }

  void _branche() => widget.controleur.branche(
        touche: _touche,
        joueur: _joueur,
        date: _date,
        fige: _fige,
      );

  @override
  void initState() {
    super.initState();
    _branche();
  }

  @override
  void didUpdateWidget(Pelouse old) {
    super.didUpdateWidget(old);
    if (old.controleur != widget.controleur) old.controleur.debranche();
    _branche();
    _envoie();
  }

  @override
  void dispose() {
    widget.controleur.debranche();
    final pont = _pont;
    final hote = _hote;
    if (pont != null && hote != null) {
      pont.callMethodVarArgs('fin'.toJS, [hote]);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _simple
      ? PelouseSimple(etat: widget.etat, zone: widget.zone)
      : HtmlElementView.fromTagName(
          tagName: 'div',
          onElementCreated: _creee,
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        );
}
