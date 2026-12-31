import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:petit_filet/core/club/club_kits.dart';
import 'package:petit_filet/core/logging/app_logger.dart';
import 'package:petit_filet/core/nuit/nuit.dart';
import 'package:petit_filet/features/avatar/domain/avatar.dart';
import 'package:petit_filet/features/avatar/domain/avatar_ancien.dart';
import 'package:petit_filet/features/avatar/presentation/visage_dessin_stub.dart'
    if (dart.library.js_interop) 'package:petit_filet/features/avatar/presentation/visage_dessin_web.dart';
import 'package:petit_filet/features/matches/domain/jersey_option.dart';

/// Le joueur en pied ou en gros plan, sans fond.
class VisageAvatar extends StatefulWidget {
  const VisageAvatar({
    required this.avatar,
    required this.hauteur,
    this.gardien = false,
    this.entier = false,
    super.key,
  });

  final Avatar avatar;
  final double hauteur;
  final bool gardien;
  final bool entier;

  @override
  State<VisageAvatar> createState() => _VisageAvatarState();
}

class _VisageAvatarState extends State<VisageAvatar> {
  // Les images déjà faites : changer d'onglet ne redessine rien.
  static final _faits = <String, Uint8List?>{};

  /// Un dessin après l'autre, pour que l'écran reste vif.
  static Future<void> _file = Future.value();

  Uint8List? _image;
  bool _fini = false;
  String? _cle;

  void _dessine() {
    final kit = JerseyOption.france.kit;
    final g = widget.gardien;
    final traits = {
      ...ancienDessin(widget.avatar),
      'm': colorToHex(g ? kit.goalkeeperBody : kit.body).toLowerCase(),
      'f': colorToHex(g ? kit.goalkeeperTrim : kit.trim).toLowerCase(),
      'p': (g ? kit.goalkeeperPattern : kit.pattern).index,
      if (g) 'gb': 1,
      if (widget.entier) 'entier': true,
    };
    final h = widget.hauteur;
    final finesse = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 3.0);
    final cle = '$h $finesse $traits';
    if (cle == _cle) return;
    _cle = cle;
    if (_faits.containsKey(cle)) {
      _image = _faits[cle];
      _fini = true;
      return;
    }
    _file = _file.then((_) async {
      if (!mounted || _cle != cle) return;
      Uint8List? image;
      try {
        image = await dessineVisage(h, h, finesse, traits);
        if (_faits.length > 120) _faits.clear();
        _faits[cle] = image;
      } catch (error, trace) {
        AppLogger.error('avatar.visage', error, trace);
      }
      if (!mounted || _cle != cle) return;
      setState(() {
        _image = image;
        _fini = true;
      });
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _dessine();
  }

  @override
  void didUpdateWidget(VisageAvatar old) {
    super.didUpdateWidget(old);
    _dessine();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.hauteur,
        child: _image != null
            ? Image.memory(_image!, gaplessPlayback: true)
            : _fini
                ? Icon(
                    NuitIcones.personne,
                    size: widget.hauteur * .7,
                    color: NuitCouleurs.gris,
                  )
                : null,
      );
}
