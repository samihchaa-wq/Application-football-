import 'package:flutter/material.dart';

/// Message du Live qui doit rester lisible : une erreur d'enregistrement ou
/// une saisie hors connexion, pendant qu'on suit le match, disparaissait au
/// bout de 4 s sans qu'on ait eu le temps de lever les yeux du terrain. Il
/// reste 10 s et se ferme d'une touche.
SnackBar liveNoticeSnackBar(String message) => SnackBar(
      content: Text(message),
      duration: const Duration(seconds: 10),
      showCloseIcon: true,
    );
