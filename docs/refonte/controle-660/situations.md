# Les 339 situations de la revue du 26 décembre

[Retour au contrôle final](README.md)

Chaque situation de maquette a été comparée à l'appli les 26 et 27 décembre 2026. La maquette et l'appli sont mesurées au même endroit, à 393 points de large : textes, tailles, couleurs, icônes, fonds, traits et places. **Conforme** veut dire : aucun écart au-delà d'un point et demi, hors noms et chiffres fictifs. Les écarts gardés exprès sont écrits en face.

La colonne Flutter donne le nom de la photo, que refont les essais de `test/architecture/nouveau_design`. « Ancien » : une photo du même écran existe avec le nouveau design éteint. **Pas vérifié ici** : un vrai téléphone.

<a id="1-revue"></a>

## Accueil

[Maquette](../valides/1-accueil.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `attente` · Réponses pas encore ouvertes | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. Seule la date fictive diffère. |
| `aucun` · Aucun prochain match | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `charge` · Chargement | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `dehors` · Match à l’extérieur | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `direct` · Match en direct | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `essai` · Message d’abonnement | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `fin` · Coup de sifflet final | vrai site | — | Conforme, suivi image par image dans un vrai navigateur. |
| `grand` · 30 places | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `indispo` · Tu es indisponible | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `jour` · Le jour du match | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `longs` · Noms et adresse très longs | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `mitemps` · Mi-temps | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `neuf` · Club tout neuf | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `present` · Tu es présent | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `rang` · Un quart d’heure avant | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `reseau` · Pas de réseau | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `sept` · Date la plus longue | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `seul` · Un seul joueur | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `trop` · Trop de joueurs | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `veille` · La veille du match | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `vote` · Vote ouvert | vrai site | — | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |
| `ouvert` · Accueil | vrai site | Oui | Conforme, vu dans un vrai navigateur avec le terrain en 3D. |

<a id="2-revue"></a>

## Fiche du match

[Maquette](../valides/2-fiche-match.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `indispo` · Tu es indisponible | `fiche-indispo` | — | Conforme. |
| `info` · Tu as répondu | `fiche-info` | — | Conforme. |
| `longs` · Noms et adresse très longs | `fiche-longs`, `fiche-longs-bas` | — | Conforme : aucun mot coupé, la page défile jusqu’aux cinq rencontres. Les noms très longs ne passent pas à la ligne au même mot. |
| `pas` · Tu n’as pas encore répondu | `fiche-pas` | — | Conforme. |
| `quart` · Un quart d’heure avant | `fiche-quart` | — | Conforme. Les boutons Présent et Absent restaient jusqu’au coup d’envoi : ils partent un quart d’heure avant, comme sur la maquette et sur l’accueil. |
| `entre` · Match entre nous | `fiche-entre` | Oui | Conforme. |
| `joueur` · Vu par un joueur | `fiche-joueur` | Oui | Conforme. |
| `loin` · Match amical, encore loin | `fiche-loin` | Oui | Conforme. |
| `meteo` · Fiche match | `fiche-meteo` | Oui | Conforme. |
| `reseau` · Pas de réseau | `fiche-reseau` | Oui | Conforme. |
| `resp` · Vu par un responsable | `fiche-resp` | Oui | Conforme. |
| `trop` · Trop de joueurs | `fiche-trop` | Oui | Conforme. |
| `verrou` · Après le coup d’envoi | `fiche-verrou` | Oui | Conforme. |
| `vide` · Personne n’a répondu | `fiche-vide` | Oui | Conforme. |

<a id="3-revue"></a>

## Live

[Maquette](../valides/3-live.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `reseau` · Pas de réseau | `live-reseau` | — | Conforme. Les saisies gardées commencent leur ligne. |
| `autre` · Quelqu’un d’autre pilote | `live-autre` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `avantj` · Vu par un joueur | `live-avantj` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `change` · Un changement à valider | `live-change` | — | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `encours` · Le coach pilote | `live-encours` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `fini` · Match terminé | `live-fini` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `joueur` · Vu par un joueur | `live-joueur` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `longs` · Cinq au milieu, prénoms longs | `live-longs` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `mitemps` · Mi-temps | `live-mitemps` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `noms` · Prénoms sans portraits | `live-noms` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `personne` · Personne ne pilote | `live-personne` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `placer` · Live | `live-placer` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |
| `sanscoach` · Aucun coach désigné | `live-sanscoach` | Oui | Conforme. Minutes jouées toujours visibles sur le terrain : choix gardé. |

<a id="4-revue"></a>

## Compte rendu

[Maquette](../valides/4-compte-rendu.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `admin` · Vu par un admin | `termine-admin` | — | Conforme, blocs dépliés compris. |
| `inconnu` · Un joueur sans nom | `termine-inconnu` | — | Conforme sur le terrain. Seuls les vieux matchs importés ont des places sans nom : leur feuille ne garde ni les minutes, ni les votes, ni les pronos, donc pas de blocs dessous. |
| `longsf` · Noms très longs, terminé | `termine-longsf` | — | Conforme. Sur le terrain, un prénom long peut choisir l’autre côté de sa photo que sur la maquette. Un but contre son camp côté visiteurs est aligné à droite. |
| `perdu` · Défaite à l’extérieur | `termine-perdu` | — | Conforme. Les minutes, les scores et les points ont des chiffres de même largeur, un prono encadré ne décale plus le nom. |
| `vote` · Tu as voté | `termine-vote` | — | Conforme. |
| `clos` · Le vote est fermé | `termine-clos` | Oui | Conforme, faits, votes et pronos dépliés. |
| `corriger` · Compte rendu | `rendu-page` | Oui | Conforme. |
| `faits` · Les faits du match | `rendu-faits` | — | Conforme. |
| `ferme` · Trop tard pour corriger | `rendu-ferme` | Oui | Conforme. |
| `fini` · Le vote est ouvert | `termine-fini` | Oui | Conforme. Au bord du petit terrain, « Thomas Ra. » tient sur une ligne sous sa photo. |
| `longs` · Noms très longs, la saisie | `rendu-longs` | — | Conforme. |
| `pasjoue` · Match pas encore joué | `rendu-pasjoue` | Oui | Conforme. |
| `sansbut` · Aucun but | `rendu-sansbut` | — | Conforme. |
| `valider` · Juste après le match | `rendu-effectif` | Oui | Conforme. |

<a id="5-revue"></a>

## Composition

[Maquette](../valides/5-composition.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `longs` · Cinq au milieu, prénoms longs | `compo-longs` | — | Conforme. Dans l’appli, une composition enregistrée est déjà publiée : le coach touche « Modifier la composition » pour revenir ici. |
| `nouslong` · Entre nous, noms d’équipe longs | `compo-nouslong` | — | Conforme. Le cadre du nom, le crayon et « Équipe 1 » ont maintenant les mesures de la maquette. |
| `joueur` · La compo est publiée | `compo-joueur` | Oui | Conforme. |
| `nousj` · Vu par un joueur | `compo-nousj` | Oui | Conforme. |
| `nousrien` · Pas encore en ligne | `compo-nousrien` | Oui | Conforme. |
| `partager` · Partager les joueurs | `compo-partager` | Oui | Conforme. |
| `partages` · Tout le monde est réparti | `compo-partages` | Oui | Conforme. |
| `prete` · L’équipe est placée | `compo-prete` | Oui | Conforme. |
| `publiee` · La compo est publiée | `compo-publiee` | Oui | Conforme. |
| `rien` · Pas encore publiée | `compo-rien` | Oui | Conforme. |
| `terrain` · Les placer sur le terrain | `compo-terrain` | Oui | Conforme. |
| `verrou` · Un quart d’heure avant le match | `compo-verrou` | Oui | Conforme. |
| `vide` · Composition | `compo-vide` | Oui | Conforme. |
| `video` · La vidéo de la compo | `compo-video` | — | Conforme. |

<a id="abonnement-revue"></a>

## Abonnement

[Maquette](../ecrans/abonnement/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `adresse` · Adresse | `abonnement-adresse` | — | Conforme. |
| `annule` · Annulé | `abonnement-annule` | — | Conforme. |
| `avoir` · Avoir | `abonnement-avoir` | — | Conforme. |
| `contrat` · Contrat | `abonnement-contrat` | — | Conforme. La case est revenue avant sa phrase. |
| `en-attente` · En attente | `abonnement-en-attente` | — | Conforme. |
| `essai-bientot` · Essai bientôt | `abonnement-essai-bientot` | — | Conforme. |
| `essai-fini` · Essai fini | `abonnement-essai-fini` | — | Conforme. |
| `panne` · Panne | `abonnement-panne` | — | Conforme : dessin, titre et bouton rouge de la maquette. |
| `photos-plein` · Photos plein | `abonnement-photos-plein` | — | Conforme. |
| `renouveler` · Renouveler | `abonnement-renouveler` | — | Conforme. |
| `termine` · Terminé | `abonnement-termine` | — | Conforme. « Version du … acceptée pour le club » est un écart voulu : un autre admin a pu accepter. |
| `actif` · Abonnement | `abonnement-actif` | Oui | Conforme. |
| `essai` · Essai | `abonnement-essai` | Oui | Conforme. |
| `merci` · Merci | `abonnement-merci` | Oui | Conforme. |

<a id="badges-admin-revue"></a>

## Création et attribution des badges

[Maquette](../ecrans/badges-admin/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `decerne-a-tous` · Décerné a tous | `badges-decerne-a-tous` | — | Conforme, comparé au point près. |
| `badge` · Badge | `badges-fiche` | Oui | Conforme. |
| `communs` · Administration des badges | `badges-communs` | Oui | Conforme. |
| `creer` · Créer | `badges-creer` | Oui | Conforme. |
| `decerner` · Décerner | `badges-decerner` | Oui | Conforme. |
| `mysteres` · Mystères | `badges-mysteres` | Oui | Conforme. |

<a id="calendrier-revue"></a>

## Calendrier

[Maquette](../ecrans/calendrier/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `calendrier-attente` · Calendrier attente | `calendrier-attente` | — | Conforme, mesuré au pixel. « Résultat en attente » suit maintenant l'heure du club. |
| `calendrier-direct` · Calendrier direct | `calendrier-direct` | — | Conforme, mesuré au pixel. « En direct » suit maintenant l'heure du club. |
| `calendrier-indispo` · Calendrier indisponibilité | `calendrier-indispo` | — | Conforme, mesuré au pixel. |
| `calendrier-joue` · Calendrier joué | `calendrier-joue` | — | Conforme, mesuré au pixel. |
| `calendrier-prochain` · Calendrier prochain | `calendrier-prochain` | — | Conforme, mesuré au pixel. |
| `calendrier` · Calendrier | `calendrier` | Oui | Conforme. |
| `calendrier-admin` · Calendrier admin | `calendrier-admin` | Oui | Conforme. |
| `calendrier-neuf` · Calendrier neuf | `calendrier-neuf` | Oui | Conforme. |
| `calendrier-panne` · Calendrier panne | `calendrier-panne` | Oui | Conforme. |
| `calendrier-passe` · Calendrier passé | `calendrier-passe` | Oui | Conforme. |
| `calendrier-vide` · Calendrier vide | `calendrier-vide` | Oui | Conforme. |

<a id="club-conditions-revue"></a>

## Club et conditions

[Maquette](../ecrans/club-conditions/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `choix-creer` · Choix créer | `choix-creer` | — | Conforme, comparé au point près. |
| `choix-fin-club` · Choix fin club | `choix-fin-club` | — | Conforme, comparé au point près. |
| `choix-lien` · Choix lien | `choix-lien` | — | Conforme, comparé au point près. |
| `choix-refuse` · Choix refusé | `choix-refuse` | — | Conforme : l'essai refuse le code, on revient à la première étape et le message vient sous le champ. |
| `texte-cgv` · Texte CGV | `texte-cgv` | — | Conforme ; seules les coordonnées de l'éditeur, fausses dans la maquette, changent. |
| `texte-mentions` · Texte mentions | `texte-mentions` | — | Conforme ; seules les coordonnées de l'éditeur, fausses dans la maquette, changent. |
| `choix` · Choix | `c-1` | — | Conforme. |
| `choix-fin` · Choix fin | `c-3` | — | Conforme. |
| `choix-toi` · Choix toi | `c-2` | — | Conforme. |
| `conditions` · Conditions du club | `conditions` | Oui | Conforme. |
| `premiere-fois` · Premiere fois | `premiere-fois` | Oui | Conforme. |
| `supprimer` · Supprimer | `supprimer` | Oui | Conforme. |
| `texte-cgu` · Texte CGU | `texte-cgu` | Oui | Conforme. |
| `texte-confidentialite` · Texte confidentialité | `texte-confidentialite` | Oui | Conforme. |
| `texte-donnees-club` · Texte données club | `texte-donnees-club` | Oui | Conforme. |
| `texte-rien` · Texte rien | `texte-rien` | Oui | Conforme. |

<a id="connexion-revue"></a>

## Connexion et inscription

[Maquette](../ecrans/connexion/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `code-refuse` · Code refusé | `code-refuse` | — | Conforme : l'essai refuse le code, on revient à la première étape et le message vient sous le champ. |
| `inscription-lien` · Inscription lien | `inscription-lien` | — | Conforme, comparé au point près. |
| `club-cree` · Club créé | `club-cree` | Oui | Conforme. |
| `compte-cree` · Compte créé | `compte-cree` | Oui | Conforme. |
| `connexion` · Connexion | `connexion` | Oui | Conforme. |
| `connexion-message` · Connexion message | `connexion-message` | Oui | Conforme. |
| `connexion-refusee` · Connexion refusee | `connexion-erreur` | Oui | Conforme. |
| `email-confirme` · E-mail confirmé | `email-confirme` | Oui | Conforme. |
| `email-en-cours` · E-mail en cours | `email-en-cours` | Oui | Conforme. |
| `email-invalide` · E-mail invalide | `email-invalide` | Oui | Conforme. |
| `email-panne` · E-mail panne | `email-panne` | Oui | Conforme. |
| `inscription` · Inscription | `inscription` | Oui | Conforme. |
| `inscription-club` · Inscription club | `inscription-club` | Oui | Conforme. |
| `inscription-fin` · Inscription fin | `e-joueur-4` | — | Conforme. |
| `inscription-fin-club` · Inscription fin club | `e-club-4` | — | Conforme. |
| `inscription-secret` · Inscription secret | `e-joueur-3` | — | Conforme. |
| `inscription-toi` · Inscription toi | `e-joueur-2` | — | Conforme. |
| `nouveau` · Nouveau | `nouveau-mot-de-passe` | Oui | Conforme. |
| `nouveau-code` · Nouveau code | `nouveau-code` | Oui | Conforme. |
| `nouveau-lien` · Nouveau lien | `nouveau-lien` | Oui | Conforme. |
| `nouveau-perime` · Nouveau périmé | `nouveau-lien-perime` | Oui | Conforme. |
| `oublie` · Oublié | `mot-de-passe-oublie` | Oui | Conforme. |
| `oublie-envoye` · Oublié envoyé | `mot-de-passe-envoye` | Oui | Conforme. |

<a id="effectif-revue"></a>

## Effectif et invitations

[Maquette](../ecrans/effectif/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `effectif-panne` · Effectif panne | `effectif-panne` | — | Conforme, mesuré au pixel. La phrase de la maquette s'écrit quand le réseau manque. |
| `effectif-vide` · Effectif vide | `effectif-vide` | — | Conforme, mesuré au pixel. |
| `file-vide` · File vide | `file-vide` | — | Conforme, mesuré au pixel. |
| `invites-aucun` · Invites aucun | `invites-aucun` | — | Conforme, mesuré au pixel. |
| `invites-sans-match` · Invites sans match | `invites-sans-match` | — | Conforme, mesuré au pixel. |
| `attente-compte` · Attente compte | `attente-compte` | Oui | Conforme. |
| `demandes` · Demandes | `demandes` | Oui | Conforme. |
| `effectif` · Effectif | `effectif` | Oui | Conforme. |
| `file` · Liste d’attente | `file` | Oui | Conforme. |
| `file-admin` · File admin | `file-admin` | Oui | Conforme. |
| `invites` · Invités | `invites` | Oui | Conforme. |
| `membre` · Membre | `membre` | Oui | Conforme. |
| `membre-moi` · Membre moi | `membre-moi` | Oui | Conforme. |
| `membre-sans` · Membre sans | `membre-sans` | Oui | Conforme. |
| `membres` · Membres et demandes | `membres` | Oui | Conforme. |
| `membres-seul` · Membres seul | `membres-seul` | Oui | Conforme. |

<a id="gestionnaire-revue"></a>

## Espace gestionnaire

[Maquette](../ecrans/gestionnaire/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `calme` · Calme | `gest-calme` | — | Conforme. |
| `essai` · Essai | `gest-essai` | — | Conforme. |
| `muets` · Muets | `gest-muets` | — | Conforme : jamais de faux chiffre. |
| `panne` · Panne | `gest-panne` | — | Conforme. |
| `refuse` · Refusé | `gest-refuse` | — | Conforme. |
| `suspendu` · Suspendu | `gest-suspendu` | — | Conforme. |
| `accueil` · Gestionnaire | `gest-accueil` | Oui | Conforme. |
| `caisse` · Caisse | `gest-caisse` | Oui | Conforme. |
| `club` · Club | `gest-club` | Oui | Conforme. |
| `clubs` · Clubs | `gest-clubs` | Oui | Conforme. |
| `mails` · Mails | `gest-mails` | Oui | Conforme. |
| `plus` · Plus | `gest-plus` | Oui | Conforme. |
| `reglages` · Réglages | `gest-reglages` | Oui | Conforme. |
| `risques` · Risques | `gest-risques` | Oui | Conforme. |
| `services` · Services | `gest-services` | Oui | Conforme. |

<a id="identite-maillots-revue"></a>

## Identité et maillots

[Maquette](../ecrans/identite-maillots/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `maillot` · Maillot | `maillots` | — | Conforme, comparé au point près. |
| `maillot-gardien` · Maillot gardien | `maillots-gardien` | — | Conforme, comparé au point près. |
| `supprimes` · Supprimés | `identite-supprimes` | — | Conforme ; la flèche qui montre que la bulle s’ouvre est gardée. |
| `un-seul` · Un seul | `identite-un-seul` | — | Conforme ; le dernier maillot proposé ne se supprime pas (vérifié). |
| `identite` · Identité et maillots | `maillots` | Oui | Conforme. |
| `maillot-noir` · Maillot noir | `maillots-noir` | Oui | Conforme. |

<a id="indisponibilites-erreurs-revue"></a>

## Indisponibilités et erreurs

[Maquette](../ecrans/indisponibilites-erreurs/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `introuvable-dehors` · Introuvable extérieur | `introuvable-dehors` | — | Conforme : seul le bouton change, et il mène à la connexion. |
| `hors-ligne` · Hors ligne | `hors-ligne` | Oui | Conforme. |
| `incident` · Incident | `incident` | Oui | Conforme. |
| `indispo` · Indisponibilités | `indispo` | Oui | Conforme. |
| `indispo-date` · Indisponibilité date | `indispo-date` | Oui | Conforme. |
| `indispo-equipe` · Indisponibilité équipe | `indispo-equipe` | Oui | Conforme. |
| `indispo-equipe-vide` · Indisponibilité équipe vide | `indispo-equipe-vide` | Oui | Conforme. |
| `indispo-form` · Indisponibilité form | `indispo-form` | Oui | Conforme. |
| `indispo-panne` · Indisponibilité panne | `indispo-panne` | Oui | Conforme. |
| `indispo-vide` · Indisponibilité vide | `indispo-vide` | Oui | Conforme. |
| `introuvable` · Introuvable | `introuvable` | Oui | Conforme. |
| `suspendu-admin` · Suspendu admin | `suspendu-admin` | Oui | Conforme. |
| `suspendu-ferme` · Suspendu fermé | `suspendu-ferme` | Oui | Conforme. |
| `suspendu-joueur` · Suspendu joueur | `suspendu-joueur` | Oui | Conforme. |

<a id="joueur-badges-revue"></a>

## Fiche joueur et armoire

[Maquette](../ecrans/joueur-badges/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `armoire-admin` · Armoire admin | `armoire-admin` | — | Conforme. |
| `classement-passes` · Classement passes | `classement-passes` | — | Conforme. |
| `joueur-debut` · Joueur début | `joueur-debut` | — | Conforme. |
| `joueur-rien` · Joueur rien | `joueur-rien` | — | Conforme. |
| `armoire` · Armoire à badges | `armoire` | Oui | Conforme, feuilles comprises. Les quatre badges des jours sur l'appli y sont. |
| `armoire-vide` · Armoire vide | `armoire-vide` | Oui | Conforme. |
| `classement-buts` · Classement buts | `classement-buts` | Oui | Conforme. |
| `classement-victoires` · Classement victoires | `classement-victoires` | Oui | Conforme. |
| `joueur` · Fiche joueur | `joueur` | Oui | Conforme. |
| `joueur-carriere` · Joueur carriere | `joueur-carriere` | Oui | Conforme. |

<a id="licences-revue"></a>

## Licences et dépenses

[Maquette](../ecrans/licences/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `a-jour` · A jour | `licences-a-jour` | — | Conforme, mesuré au pixel. |
| `impayes` · Impayés | `licences-impayes` | — | Conforme, mesuré au pixel. |
| `licence-seule` · Licence seule | `licences-licence-seule` | — | Conforme, mesuré au pixel. |
| `panne` · Panne | `licences-panne` | — | Conforme : dessin, phrase et bouton rouge de la maquette. |
| `sans-saison` · Sans saison | `licences-sans-saison` | — | Conforme, mesuré au pixel. |
| `licences` · Licences et dépenses | `licences` | Oui | Conforme. |
| `vide` · Vide | `licences-vide` | Oui | Conforme. |

<a id="matchs-revue"></a>

## Création et modification des matchs

[Maquette](../ecrans/matchs/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `carnet-vide` · Carnet vide | `carnet-vide` | Oui | Conforme. |
| `entre-nous` · Entre nous | `entre-nous` | — | Conforme. Sans pronostics, la phrase dit seulement que la composition ouvre aussi. |
| `equipes` · Équipes adverses | `equipes` | Oui | Conforme, feuilles comprises (modifier, supprimer, équipe conservée). |
| `evenement` · Événement | `evenement` | — | Conforme. |
| `importer` · Importer | `importer` | Oui | Conforme. |
| `importer-faux` · Importer faux | `importer-faux` | — | Conforme. |
| `importer-lu` · Importer lu | `importer-lu` | — | Conforme. L'appli montre les vingt premiers matchs, et non quatre : c'est la seule vérification avant l'import. |
| `modifier` · Modifier un match | `modifier` | Oui | Conforme. Différence voulue : le nombre de joueurs convoqués reste modifiable. |
| `modifier-evenement` · Modifier un événement | `modifier-evenement` | Oui | Conforme. Différence voulue : le choix de la saison reste au-dessus du titre. |
| `nouveau` · Créer un match | `nouveau` | Oui | Conforme, feuilles comprises (adversaire, jour, heure, stade). Aucun maillot n'est choisi d'avance, comme dans l'ancienne appli. |
| `nouveau-rempli` · Nouveau rempli | `nouveau-rempli` | Oui | Conforme. |
| `passe` · Match passé | `passe` | Oui | Conforme, feuilles comprises. |
| `passe-compo` · Passé composition | `passe-compo-remplie` | — | Conforme. Les dispositifs sont ceux de l'appli, plus nombreux. |
| `passe-rempli` · Passé rempli | `passe-rempli` | — | Conforme. |
| `stades` · Stades | `stades` | Oui | Conforme, feuilles comprises. |

<a id="notifier-revue"></a>

## Envoi de notifications

[Maquette](../ecrans/notifier/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `quelques-uns` · Quelques uns | `notifier-quelques-uns` | — | Conforme, comparé au point près. |
| `trop-long` · Trop long | `notifier-trop-long` | — | Conforme ; rien ne part tant que le titre est trop long (vérifié). |
| `rempli` · Rempli | `notifier-rempli` | Oui | Conforme. |
| `vide` · Envoi d’une notification | `notifier` | Oui | Conforme. |

<a id="parametres-notifications-revue"></a>

## Paramètres et notifications

[Maquette](../ecrans/parametres-notifications/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `parametres-coupees` · Parametres coupées | `parametres-coupees` | — | Conforme, mesuré au pixel. |
| `calendrier` · Calendrier | `calendrier-feuille` | Oui | Conforme. |
| `installer` · Installer | `installer` | Oui | Conforme. |
| `notifications` · Notifications | `notifications` | Oui | Conforme. |
| `notifications-menage` · Notifications suppression | `notifications-menage` | Oui | Conforme, mesuré au pixel, avec la confirmation « Effacer toutes » (`notifications-effacer`). |
| `notifications-panne` · Notifications panne | `notifications-panne` | Oui | Conforme. |
| `notifications-vide` · Notifications vide | `notifications-vide` | Oui | Conforme. |
| `parametres` · Paramètres | `parametres` | Oui | Conforme. |
| `parametres-admin` · Parametres admin | `parametres-admin` | Oui | Conforme. |

<a id="profil-revue"></a>

## Profil et avatar

[Maquette](../ecrans/profil/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `avatar-barbe` · Avatar barbe | `avatar-barbe` | — | Conforme : quatre par ligne ; visages comparés dans un vrai navigateur |
| `avatar-couleur` · Avatar couleur | `avatar-couleur` | — | Conforme, visages comparés dans un vrai navigateur |
| `avatar-coupe` · Avatar coupé | `avatar-coupe` | — | Conforme, visages comparés dans un vrai navigateur |
| `profil-admin` · Profil admin | `profil-admin` | — | Conforme |
| `profil-change` · Profil change | `profil-change` | — | Conforme : le bouton arrive avec le changement et repart |
| `profil-gardien` · Profil gardien | `profil-gardien` | — | Conforme, maillot du gardien vérifié dans un vrai navigateur |
| `profil-photo` · Profil photo | `profil-cadre` | — | Conforme : l'image est cadrée dans un rond |
| `profil-refus` · Profil refus | `profil-refus` | — | Conforme : « Garder le fond » passe au cadrage |
| `avatar` · Mon avatar | `avatar` | — | Conforme, visage comparé dans un vrai navigateur |
| `profil` · Profil | `profil` | Oui | Conforme. |
| `profil-email` · Profil e-mail | `profil-email` | Oui | Conforme. |
| `profil-neuf` · Profil neuf | `profil-neuf` | Oui | Conforme. |

<a id="pronos-vote-revue"></a>

## Pronostics et votes

[Maquette](../ecrans/pronos-vote/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `prono-coupe` · Pronostic coupé | `prono-coupe` | — | Conforme. |
| `prono-dehors` · Pronostic extérieur | `prono-dehors` | — | Conforme. |
| `prono-nul` · Pronostic nul | `prono-nul` | — | Conforme. |
| `prono-perdu` · Pronostic perdu | `prono-perdu` | — | Conforme. |
| `vote-absent` · Vote absent | `vote-absent` | — | Conforme. |
| `vote-tot` · Vote tot | `vote-tot` | — | Conforme. |
| `prono` · Pronostic | `prono` | Oui | Conforme. |
| `prono-fait` · Pronostic fait | `prono-fait` | Oui | Conforme. |
| `prono-ferme` · Pronostic fermé | `prono-ferme` | Oui | Conforme. |
| `pronos` · Classement des pronostics | `pronos` | Oui | Conforme. |
| `pronos-vide` · Pronostics vide | `pronos-vide` | Oui | Conforme. |
| `vote` · Vote du match | `vote` | Oui | Conforme. |
| `vote-fait` · Vote fait | `vote-fait` | Oui | Conforme. |
| `vote-fin` · Vote fin | `vote-fin` | Oui | Conforme. |
| `vote-panne` · Vote panne | `vote-panne` | — | Conforme. |

<a id="recap-revue"></a>

## Bilan et Ballon d’or

[Maquette](../ecrans/recap/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `apercu` · Apercu | `apercu` | — | Conforme. |
| `attente` · Attente | `attente` | — | Conforme. |
| `aucune` · Aucune | `aucune` | — | Conforme. |
| `egalite` · Égalité | `egalite` | — | Conforme. |
| `gagne` · Gagné | `gagne` | — | Conforme. |
| `gardien` · Gardien | `gardien` | — | Conforme. |
| `pas-encore` · Pas encore | `pas-encore` | — | Conforme. |
| `sans-but` · Sans but | `bilan-debut-goals` | — | Conforme. |
| `vote` · Vote | `vote` | — | Conforme. |
| `vote-choisi` · Vote choisi | `vote-choisi` | — | Conforme. |
| `vote-echec` · Vote échec | `vote-echec` | — | Conforme. |
| `vote-fini` · Vote fini | `vote-fini` | — | Conforme. |
| `vote-reserve` · Vote réservé | `vote-reserve` | — | Conforme. |
| `vote-vide` · Vote vide | `vote-vide` | — | Conforme. |
| `badges` · Badges | `bilan-badges` | Oui | Conforme. |
| `buts` · Buts | `bilan-goals` | Oui | Conforme. |
| `cage` · Cage | `bilan-cleanSheets` | Oui | Conforme. |
| `debut` · Bilan de saison | `bilan-opening` | Oui | Conforme. |
| `delai` · Délai | `bilan-responsiveness` | Oui | Conforme. |
| `deux-duos` · Deux duos | `bilan-debut-duo` | Oui | Conforme. La couleur suit la place de l'écran dans le bilan. |
| `duo` · Duo | `bilan-duo` | Oui | Conforme. |
| `fiche` · Fiche | `bilan-closing` | Oui | Conforme. |
| `homme` · Homme | `bilan-motm` | Oui | Conforme. |
| `matchs` · Matchs | `bilan-matches` | Oui | Conforme. |
| `onze` · Onze | `bilan-xi` | Oui | Conforme. |
| `panne` · Panne | `panne` | Oui | Conforme. |
| `passes` · Passes | `bilan-assists` | Oui | Conforme. |
| `poste` · Poste | `bilan-position` | Oui | Conforme. |
| `pourcentage` · Pourcentage | `bilan-winRate` | Oui | Conforme. |
| `pronos` · Pronostics | `bilan-predictions` | Oui | Conforme. |
| `resultats` · Résultats | `resultats` | Oui | Conforme. |
| `sans-badge` · Sans badge | `bilan-debut-badges` | Oui | Conforme. |
| `sans-match` · Sans match | `bilan-debut-winRate` | Oui | Conforme. |
| `sans-poste` · Sans poste | `bilan-debut-position` | Oui | Conforme. |
| `sans-reponse` · Sans reponse | `bilan-debut-responsiveness` | Oui | Conforme. |
| `serie` · Série | `bilan-streak` | Oui | Conforme. |
| `supporter` · Supporter | `bilan-fan` | Oui | Conforme. |
| `suspense` · Suspense | `suspense` | Oui | Conforme. |
| `victoires` · Victoires | `bilan-results` | Oui | Conforme. |
| `vote-accueil` · Vote accueil | `vote-accueil` | Oui | Conforme. |
| `vote-pour` · Vote pour | `bilan-votedFor` | Oui | Conforme. |

<a id="reglages-club-revue"></a>

## Réglages du club

[Maquette](../ecrans/reglages-club/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `reglages-convocations` · Réglages convocations | `reglages-convocations` | — | Conforme, comparé au point près. |
| `reglages-jeux` · Réglages jeux | `reglages-jeux` | — | Conforme, comparé au point près. |
| `reglages-matchs` · Réglages matchs | `reglages-matchs` | — | Conforme, comparé au point près. |
| `reglages-minimum` · Réglages minimum | `reglages-minimum` | — | Conforme, comparé au point près. |
| `coordonnees` · Coordonnees | `reglages-coordonnees` | Oui | Conforme. |
| `invitation` · Invitation | `reglages-invitation` | Oui | Conforme. |
| `invitation-perimee` · Invitation périmée | `invitation-perimee` | — | Conforme. |
| `reglages` · Réglages du club | `reglages` | Oui | Conforme. |

<a id="reglages-notifications-revue"></a>

## Préférences de notification

[Maquette](../ecrans/reglages-notifications/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `bloquees` · Bloquées | `notifs-bloquees` | — | Conforme, mesuré au pixel, après l'appui sur l'interrupteur. |
| `indisponibles` · Indisponibles | `notifs-indisponibles` | — | Conforme, mesuré au pixel. |
| `moins` · Moins | `notifs-moins` | — | Conforme, mesuré au pixel : ce que le club n'utilise pas disparaît. |
| `admin` · Préférences de notification | `notifs-admin` | Oui | Conforme. |
| `coupees` · Coupées | `notifs-coupees` | Oui | Conforme. |
| `joueur` · Joueur | `notifs-joueur` | Oui | Conforme. |
| `pause` · Pause | `notifs-pause` | Oui | Conforme. |

<a id="saison-revue"></a>

## Saison

[Maquette](../ecrans/saison/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `bientot-finie` · Bientôt finie | `saison-bientot-finie` | — | Conforme : bulle dorée et phrase de la maquette. |
| `bloquee` · Bloquée | `saison-bloquee` | — | Conforme, comparé au point près. |
| `sans-ballon` · Sans ballon | `saison-sans-ballon` | — | Conforme, comparé au point près. |
| `vote-termine` · Vote terminé | `saison-vote-termine` | — | Conforme ; nominés rangés par ordre alphabétique, comme dans l’appli. |
| `aucune` · Aucune | `saison-aucune` | Oui | Conforme. |
| `categorie` · Categorie | `saison-categorie` | Oui | Conforme. |
| `saison` · Saison | `saison` | Oui | Conforme. |

<a id="statistiques-revue"></a>

## Statistiques

[Maquette](../ecrans/statistiques/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `stats-panne` · Statistiques panne | `stats-panne` | — | Conforme, mesuré au pixel. |
| `equipe` · Statistiques de l’équipe | `equipe` | Oui | Conforme. |
| `equipe-debut` · Équipe début | `equipe-vide` | Oui | Conforme. |
| `stats` · Statistiques des joueurs | `stats` | Oui | Conforme. |
| `stats-buts` · Statistiques buts | `stats-buts` | Oui | Conforme. |
| `stats-vide` · Statistiques vide | `stats-vide` | Oui | Conforme. |

