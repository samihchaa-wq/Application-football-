import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/core/pelouse/pelouse_js.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/presentation/avatar_vivant_etat.dart';
import 'package:web/web.dart' as web;

/// L'avatar en 3D, qu'on fait tourner du doigt. Le personnage n'est téléchargé
/// qu'ici, la première fois.
class AvatarVivant extends StatefulWidget {
  const AvatarVivant({
    required this.avatar,
    required this.vue,
    required this.niveau,
    this.gardien = false,
    super.key,
  });

  final Avatar avatar;
  final VueAvatar vue;

  /// Son niveau de jonglage, de 0 à 4.
  final int niveau;
  final bool gardien;

  @override
  State<AvatarVivant> createState() => _AvatarVivantState();
}

class _AvatarVivantState extends State<AvatarVivant> {
  web.HTMLElement? _hote;
  JSObject? _pont;
  String? _envoye;
  bool _pret = false;

  /// L'appareil refuse le dessin, ou les fichiers n'arrivent pas.
  bool _sans = false;

  Future<void> _creee(Object element) async {
    final hote = _hote = element as web.HTMLElement;
    // Le toucher traverse jusqu'à l'appli.
    hote.style.pointerEvents = 'none';
    try {
      await PelouseJs.charge(PelouseJs.avatar);
      if (!mounted) return;
      _pont = PelouseJs.objet('PFAvatar');
      _envoie();
    } catch (error, trace) {
      _rate(error, trace);
    }
  }

  void _rate(Object error, [StackTrace? trace]) {
    AppLogger.error('avatar.dessin', error, trace);
    if (mounted) setState(() => _sans = true);
  }

  void _envoie() {
    final pont = _pont;
    final hote = _hote;
    if (pont == null || hote == null) return;
    final json = jsonEncode(
      etatDuDessin(
        widget.avatar,
        vue: widget.vue,
        niveau: widget.niveau,
        gardien: widget.gardien,
      ),
    );
    if (json == _envoye) return;
    if (_envoye == null) {
      pont.callMethodVarArgs('monter'.toJS, [
        hote,
        json.toJS,
        ((JSString? rate) {
          if (rate != null) {
            _rate(StateError(rate.toDart));
          } else if (mounted && !_pret) {
            setState(() => _pret = true);
          }
        }).toJS,
      ]);
    } else {
      pont.callMethodVarArgs('etat'.toJS, [hote, json.toJS]);
    }
    _envoye = json;
  }

  void _tourne(double dx, {bool fini = false}) {
    final hote = _hote;
    if (hote == null) return;
    _pont?.callMethodVarArgs('tourne'.toJS, [hote, dx.toJS, fini.toJS]);
  }

  @override
  void didUpdateWidget(AvatarVivant old) {
    super.didUpdateWidget(old);
    _envoie();
  }

  @override
  void dispose() {
    final hote = _hote;
    if (hote != null) _pont?.callMethodVarArgs('fin'.toJS, [hote]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _sans
      ? const AvatarSansDessin()
      : GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => _tourne(d.delta.dx),
          onHorizontalDragEnd: (_) => _tourne(0, fini: true),
          onHorizontalDragCancel: () => _tourne(0, fini: true),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: HtmlElementView.fromTagName(
                  tagName: 'div',
                  onElementCreated: _creee,
                  hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                ),
              ),
              if (!_pret) const NuitAttend(taille: 32),
            ],
          ),
        );
}
