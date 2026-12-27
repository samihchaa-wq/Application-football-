# Les 339 situations de la revue du 26 décembre

[Retour au contrôle final](README.md)

Les identifiants sont ceux des scénarios de maquette. La colonne Flutter donne le nom de la capture sans extension. **À produire** signifie que la revue n'a pas trouvé de vue directement comparable. « Ancien » indique la présence d’une capture du même nom avec le design désactivé. Les vues rapprochées restent à examiner à données, rôle et défilement identiques. Une observation vide ne vaut pas validation.

<a id="1-revue"></a>

## Accueil

[Maquette](../valides/1-accueil.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `attente` · Réponses pas encore ouvertes | **À produire** | — |  |
| `aucun` · Aucun prochain match | **À produire** | — |  |
| `charge` · Chargement | **À produire** | — |  |
| `dehors` · Match à l’extérieur | **À produire** | — |  |
| `direct` · Match en direct | **À produire** | — |  |
| `essai` · Message d’abonnement | **À produire** | — |  |
| `fin` · Coup de sifflet final | **À produire** | — |  |
| `grand` · 30 places | **À produire** | — |  |
| `indispo` · Tu es indisponible | **À produire** | — |  |
| `jour` · Le jour du match | **À produire** | — |  |
| `longs` · Noms et adresse très longs | **À produire** | — |  |
| `mitemps` · Mi-temps | **À produire** | — |  |
| `neuf` · Club tout neuf | **À produire** | — |  |
| `present` · Tu es présent | **À produire** | — |  |
| `rang` · Un quart d’heure avant | **À produire** | — |  |
| `reseau` · Pas de réseau | **À produire** | — |  |
| `sept` · Date la plus longue | **À produire** | — |  |
| `seul` · Un seul joueur | **À produire** | — |  |
| `trop` · Trop de joueurs | **À produire** | — |  |
| `veille` · La veille du match | **À produire** | — |  |
| `vote` · Vote ouvert | **À produire** | — |  |
| `ouvert` · Accueil | `accueil` | Oui | Le test Flutter utilise le terrain de secours. La scène 3D est contrôlée séparément. La dernière notification et le carrousel personnalisé n’apparaissent plus sur l’accueil. Vérifier l’accès aux informations via la cloche et les statistiques. |

<a id="2-revue"></a>

## Fiche du match

[Maquette](../valides/2-fiche-match.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `indispo` · Tu es indisponible | **À produire** | — |  |
| `info` · Tu as répondu | **À produire** | — |  |
| `longs` · Noms et adresse très longs | **À produire** | — |  |
| `pas` · Tu n’as pas encore répondu | **À produire** | — |  |
| `quart` · Un quart d’heure avant | **À produire** | — |  |
| `entre` · Match entre nous | `f-nous` | Oui | Même type de rencontre. La référence ouvre les informations et la capture Flutter ouvre l’effectif. Seuls le bandeau et les onglets sont comparables. |
| `joueur` · Vu par un joueur | `f-joueur` | Oui |  |
| `loin` · Match amical, encore loin | `f-loin` | Oui | Match éloigné dans le calendrier. Le type et les données de l’adversaire diffèrent. Comparer le message d’ouverture des réponses. |
| `meteo` · Fiche match | `f-info` | Oui | Avec météo, les réponses, l’adresse, la convocation et les quatre onglets sont présents. Les emblèmes et les valeurs dépendent du club. La transition de l’accueil vers la fiche reprend les équipes. L’adresse ne se déplace pas mot par mot comme dans le prototype. |
| `reseau` · Pas de réseau | `f-panne` | Oui | L’erreur et le bouton de reprise sont visibles dans l’onglet Effectif. Le test ne couvre pas le retour du réseau. |
| `resp` · Vu par un responsable | `f-effectif` | Oui |  |
| `trop` · Trop de joueurs | `f-trop` | Oui |  |
| `verrou` · Après le coup d’envoi | `f-verrou` | Oui |  |
| `vide` · Personne n’a répondu | `f-vide` | Oui |  |

<a id="3-revue"></a>

## Live

[Maquette](../valides/3-live.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `reseau` · Pas de réseau | **À produire** | — |  |
| `autre` · Quelqu’un d’autre pilote | `live-autre` | Oui |  |
| `avantj` · Vu par un joueur | `live-avantj` | Oui | Vue joueur avant le coup d’envoi. Le test isole le terrain et le banc. |
| `change` · Un changement à valider | `live-change` | — |  |
| `encours` · Le coach pilote | `live-encours` | Oui |  |
| `fini` · Match terminé | `live-fini` | Oui |  |
| `joueur` · Vu par un joueur | `live-joueur` | Oui | Vue joueur en cours de jeu. Le test isole le score, le terrain et les faits du match. |
| `longs` · Cinq au milieu, prénoms longs | `live-longs` | Oui |  |
| `mitemps` · Mi-temps | `live-mitemps` | Oui |  |
| `noms` · Prénoms sans portraits | `live-noms` | Oui |  |
| `personne` · Personne ne pilote | `live-personne` | Oui |  |
| `placer` · Live | `live-placer` | Oui | La capture du test montre uniquement la zone du Live. Le banc à gauche, le système, les ajouts et les retraits sont présents. Les repères et le mode de déplacement demandent un essai tactile. |
| `sanscoach` · Aucun coach désigné | `live-sanscoach` | Oui |  |

<a id="4-revue"></a>

## Compte rendu

[Maquette](../valides/4-compte-rendu.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `admin` · Vu par un admin | **À produire** | — |  |
| `inconnu` · Un joueur sans nom | **À produire** | — |  |
| `longsf` · Noms très longs, terminé | **À produire** | — |  |
| `perdu` · Défaite à l’extérieur | **À produire** | — |  |
| `vote` · Tu as voté | **À produire** | — |  |
| `clos` · Le vote est fermé | `t-clos` | Oui | La composition et le score sont visibles. Le test ne montre pas tout le contenu situé sous le terrain. |
| `corriger` · Compte rendu | `rendu-page` | Oui | Même étape de correction. Vérifier la hauteur du terrain et la place des boutons avec le clavier sur téléphone. L’animation du score a été ajoutée à la première validation réussie du compte rendu. |
| `faits` · Les faits du match | `rendu-faits` | — |  |
| `ferme` · Trop tard pour corriger | `rendu-ferme` | Oui |  |
| `fini` · Le vote est ouvert | `t-vote` | Oui |  |
| `longs` · Noms très longs, la saisie | `rendu-longs` | — | Le test isole la saisie des faits de match. Le bandeau avec les noms très longs est hors champ. |
| `pasjoue` · Match pas encore joué | `rendu-pasjoue` | Oui |  |
| `sansbut` · Aucun but | `rendu-sansbut` | — |  |
| `valider` · Juste après le match | `rendu-effectif` | Oui | Le test isole le compte rendu pendant le Live. La maquette l’intègre à la fiche de match. Les deux proposent score, onglets, terrain et validation. |

<a id="5-revue"></a>

## Composition

[Maquette](../valides/5-composition.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `longs` · Cinq au milieu, prénoms longs | **À produire** | — |  |
| `nouslong` · Entre nous, noms d’équipe longs | **À produire** | — |  |
| `joueur` · La compo est publiée | `c-joueur` | Oui | Lecture de la composition par un joueur. Les noms et les portraits dépendent de l’effectif. |
| `nousj` · Vu par un joueur | `n-lecture` | Oui | L’onglet du joueur est en lecture seule. La place des joueurs est à vérifier avec deux équipes complètes. |
| `nousrien` · Pas encore en ligne | `n-rien` | Oui |  |
| `partager` · Partager les joueurs | `n-partage` | Oui |  |
| `partages` · Tout le monde est réparti | `n-reparti` | Oui |  |
| `prete` · L’équipe est placée | `c-prete` | Oui |  |
| `publiee` · La compo est publiée | `c-publiee` | Oui | La composition est publiée. Comparer les commandes disponibles pour le responsable. |
| `rien` · Pas encore publiée | `c-rien` | Oui |  |
| `terrain` · Les placer sur le terrain | `n-terrain` | Oui |  |
| `verrou` · Un quart d’heure avant le match | `c-verrou` | Oui |  |
| `vide` · Composition | `c-vide` | Oui | Le terrain, les postes et la simulation sont visibles. La hauteur du bouton a été ajustée dans la fiche match. Le geste de déplacement reste à essayer au doigt. |
| `video` · La vidéo de la compo | `v-07` | — | La maquette montre un instant du lecteur. Le test arrête la vidéo pendant la présentation d’un joueur. Les deux images ne sont pas synchronisées. |

<a id="abonnement-revue"></a>

## Abonnement

[Maquette](../ecrans/abonnement/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `adresse` · Adresse | **À produire** | — |  |
| `annule` · Annulé | **À produire** | — |  |
| `avoir` · Avoir | **À produire** | — |  |
| `contrat` · Contrat | **À produire** | — |  |
| `en-attente` · En attente | **À produire** | — |  |
| `essai-bientot` · Essai bientôt | **À produire** | — |  |
| `essai-fini` · Essai fini | **À produire** | — | Abonnement. Capture partielle « abonnement-a-payer », même tarif et actions, contrat non accepté dans le test. |
| `panne` · Panne | **À produire** | — |  |
| `photos-plein` · Photos plein | **À produire** | — |  |
| `renouveler` · Renouveler | **À produire** | — |  |
| `termine` · Terminé | **À produire** | — |  |
| `actif` · Abonnement | `abonnement-actif` | Oui | Le statut, les factures et les actions de gestion apparaissent dans le nouveau dessin. La terminologie des avoirs diffère. Aucune transaction réelle. |
| `essai` · Essai | `abonnement-essai` | Oui |  |
| `merci` · Merci | `abonnement-merci` | Oui |  |

<a id="badges-admin-revue"></a>

## Création et attribution des badges

[Maquette](../ecrans/badges-admin/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `decerne-a-tous` · Décerné a tous | **À produire** | — |  |
| `badge` · Badge | `badges-fiche` | Oui |  |
| `communs` · Administration des badges | `badges-communs` | Oui | Les trois onglets sont présents. Le réglage des seuils reste dans le détail. Les icônes et les exemples ne sont pas tous identiques. |
| `creer` · Créer | `badges-creer` | Oui |  |
| `decerner` · Décerner | `badges-decerner` | Oui |  |
| `mysteres` · Mystères | `badges-mysteres` | Oui |  |

<a id="calendrier-revue"></a>

## Calendrier

[Maquette](../ecrans/calendrier/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `calendrier-attente` · Calendrier attente | **À produire** | — |  |
| `calendrier-direct` · Calendrier direct | **À produire** | — |  |
| `calendrier-indispo` · Calendrier indisponibilité | **À produire** | — |  |
| `calendrier-joue` · Calendrier joué | **À produire** | — |  |
| `calendrier-prochain` · Calendrier prochain | **À produire** | — | Capture partielle « calendrier ». Les trois matchs à venir correspondent, un match terminé décale la liste. |
| `calendrier` · Calendrier | `calendrier` | Oui | Les réponses Présent et Absent restent dans la carte. La date, le résultat, le lieu et la cloche suivent la maquette. À tester depuis un lien de notification. |
| `calendrier-admin` · Calendrier admin | `calendrier-admin` | Oui |  |
| `calendrier-neuf` · Calendrier neuf | `calendrier-neuf` | Oui |  |
| `calendrier-panne` · Calendrier panne | `calendrier-panne` | Oui |  |
| `calendrier-passe` · Calendrier passé | `calendrier-passe` | Oui |  |
| `calendrier-vide` · Calendrier vide | `calendrier-vide` | Oui |  |

<a id="club-conditions-revue"></a>

## Club et conditions

[Maquette](../ecrans/club-conditions/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `choix-creer` · Choix créer | **À produire** | — |  |
| `choix-fin-club` · Choix fin club | **À produire** | — |  |
| `choix-lien` · Choix lien | **À produire** | — |  |
| `choix-refuse` · Choix refusé | **À produire** | — |  |
| `texte-cgv` · Texte CGV | **À produire** | — |  |
| `texte-mentions` · Texte mentions | **À produire** | — |  |
| `choix` · Choix | `c-1` | — | L’écran de test montre aussi une erreur de saisie. Vérifier la lisibilité du message sous le champ. |
| `choix-fin` · Choix fin | `c-3` | — |  |
| `choix-toi` · Choix toi | `c-2` | — |  |
| `conditions` · Conditions du club | `conditions` | Oui | Les choix d’âge, l’acceptation, la déconnexion et la suppression du compte restent accessibles. Le texte de la version acceptée précise qu’un autre responsable peut avoir accepté. |
| `premiere-fois` · Premiere fois | `premiere-fois` | Oui |  |
| `supprimer` · Supprimer | `supprimer` | Oui |  |
| `texte-cgu` · Texte CGU | `texte-cgu` | Oui |  |
| `texte-confidentialite` · Texte confidentialité | `texte-confidentialite` | Oui |  |
| `texte-donnees-club` · Texte données club | `texte-donnees-club` | Oui |  |
| `texte-rien` · Texte rien | `texte-rien` | Oui |  |

<a id="connexion-revue"></a>

## Connexion et inscription

[Maquette](../ecrans/connexion/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `code-refuse` · Code refusé | **À produire** | — |  |
| `inscription-lien` · Inscription lien | **À produire** | — |  |
| `club-cree` · Club créé | `club-cree` | Oui |  |
| `compte-cree` · Compte créé | `compte-cree` | Oui |  |
| `connexion` · Connexion | `connexion` | Oui | Le logo et les deux actions occupent les mêmes zones. L’ancienne carte a disparu. Le lien de récupération du mot de passe reste présent. |
| `connexion-message` · Connexion message | `connexion-message` | Oui |  |
| `connexion-refusee` · Connexion refusee | `connexion-erreur` | Oui | Les captures correspondent à des moments différents de la validation. Le message en rouge apparaît dans le test. |
| `email-confirme` · E-mail confirmé | `email-confirme` | Oui |  |
| `email-en-cours` · E-mail en cours | `email-en-cours` | Oui |  |
| `email-invalide` · E-mail invalide | `email-invalide` | Oui |  |
| `email-panne` · E-mail panne | `email-panne` | Oui |  |
| `inscription` · Inscription | `inscription` | Oui | La première étape propose de rejoindre ou créer un club. Les anciens champs sont répartis en étapes. Il faut tester le parcours complet avec un code valide et un code expiré. |
| `inscription-club` · Inscription club | `inscription-club` | Oui |  |
| `inscription-fin` · Inscription fin | `e-joueur-4` | — |  |
| `inscription-fin-club` · Inscription fin club | `e-club-4` | — |  |
| `inscription-secret` · Inscription secret | `e-joueur-3` | — |  |
| `inscription-toi` · Inscription toi | `e-joueur-2` | — |  |
| `nouveau` · Nouveau | `nouveau-mot-de-passe` | Oui |  |
| `nouveau-code` · Nouveau code | `nouveau-code` | Oui | Le test ouvre la fenêtre de saisie du code. Les champs du mot de passe restent en arrière-plan. |
| `nouveau-lien` · Nouveau lien | `nouveau-lien` | Oui |  |
| `nouveau-perime` · Nouveau périmé | `nouveau-lien-perime` | Oui |  |
| `oublie` · Oublié | `mot-de-passe-oublie` | Oui |  |
| `oublie-envoye` · Oublié envoyé | `mot-de-passe-envoye` | Oui |  |

<a id="effectif-revue"></a>

## Effectif et invitations

[Maquette](../ecrans/effectif/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `effectif-panne` · Effectif panne | **À produire** | — |  |
| `effectif-vide` · Effectif vide | **À produire** | — |  |
| `file-vide` · File vide | **À produire** | — |  |
| `invites-aucun` · Invites aucun | **À produire** | — |  |
| `invites-sans-match` · Invites sans match | **À produire** | — |  |
| `attente-compte` · Attente compte | `compte-attente` | Oui |  |
| `demandes` · Demandes | `membres-attente` | Oui |  |
| `effectif` · Effectif | `effectif` | Oui | La recherche et la liste sont présentes. La fonction d’appel utilise maintenant un composant commun. Contrôler les permissions avec deux comptes. |
| `file` · Liste d’attente | `attente` | Oui | Le classement et les compteurs restent visibles. La priorité dépend des règles du club. Le détail des présences varie selon le jeu de données. |
| `file-admin` · File admin | `attente-admin` | Oui |  |
| `invites` · Invités | `invites` | Oui | Ajout, retrait, composition et création sont visibles. Le bouton des archives est conditionnel. La page n’avait déjà pas de lien d’accès général dans l’ancienne interface. |
| `membre` · Membre | `m-adam` | Oui |  |
| `membre-moi` · Membre moi | `m-moi` | Oui |  |
| `membre-sans` · Membre sans | `m-samba` | Oui |  |
| `membres` · Membres et demandes | `membres` | Oui | L’ajout sans compte, le lien d’inscription, les demandes et la recherche restent accessibles. Les membres sans compte sont regroupés. |
| `membres-seul` · Membres seul | `m-seul` | Oui |  |

<a id="gestionnaire-revue"></a>

## Espace gestionnaire

[Maquette](../ecrans/gestionnaire/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `calme` · Calme | **À produire** | — |  |
| `essai` · Essai | **À produire** | — |  |
| `muets` · Muets | **À produire** | — |  |
| `panne` · Panne | **À produire** | — |  |
| `refuse` · Refusé | **À produire** | — |  |
| `suspendu` · Suspendu | **À produire** | — |  |
| `accueil` · Gestionnaire | `gest-accueil` | Oui | Les onglets, les tâches et la supervision sont visibles. Les alertes ne sont pas les mêmes dans les jeux d’essai. Vérifier les droits et les opérations sur un environnement de démonstration. |
| `caisse` · Caisse | `gest-caisse` | Oui | Le mois, les filtres et les indicateurs sont en tête. Les montants ne sont pas comparables. |
| `club` · Club | `gest-club` | Oui | La couleur et les actions dépendent de la situation de paiement du club. Aucune opération de paiement effectuée. |
| `clubs` · Clubs | `gest-clubs` | Oui |  |
| `mails` · Mails | `gest-mails` | Oui |  |
| `plus` · Plus | `gest-plus` | Oui |  |
| `reglages` · Réglages | `gest-reglages` | Oui |  |
| `risques` · Risques | `gest-risques` | Oui |  |
| `services` · Services | `gest-services` | Oui |  |

<a id="identite-maillots-revue"></a>

## Identité et maillots

[Maquette](../ecrans/identite-maillots/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `maillot` · Maillot | **À produire** | — |  |
| `maillot-gardien` · Maillot gardien | **À produire** | — |  |
| `supprimes` · Supprimés | **À produire** | — |  |
| `un-seul` · Un seul | **À produire** | — |  |
| `identite` · Identité et maillots | `maillots` | Oui | Le nom, l’écusson et les maillots restent modifiables. L’ancienne capture montre la modification d’un maillot, la nouvelle montre la liste. Les couleurs dépendent du club. |
| `maillot-noir` · Maillot noir | `maillots-noir` | Oui | Les couleurs du gardien et les motifs dépendent du club. Le formulaire du test est visible en entier. |

<a id="indisponibilites-erreurs-revue"></a>

## Indisponibilités et erreurs

[Maquette](../ecrans/indisponibilites-erreurs/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `introuvable-dehors` · Introuvable extérieur | **À produire** | — |  |
| `hors-ligne` · Hors ligne | `hors-ligne` | Oui |  |
| `incident` · Incident | `incident` | Oui |  |
| `indispo` · Indisponibilités | `indispo` | Oui | Les commandes de création, de modification et d’annulation sont visibles. Les états en cours et terminés sont séparés. |
| `indispo-date` · Indisponibilité date | `indispo-date` | Oui | La période affichée varie. La maquette montre le dernier jour, le test le premier. |
| `indispo-equipe` · Indisponibilité équipe | `indispo-equipe` | Oui |  |
| `indispo-equipe-vide` · Indisponibilité équipe vide | `indispo-equipe-vide` | Oui |  |
| `indispo-form` · Indisponibilité form | `indispo-form` | Oui |  |
| `indispo-panne` · Indisponibilité panne | `indispo-panne` | Oui |  |
| `indispo-vide` · Indisponibilité vide | `indispo-vide` | Oui |  |
| `introuvable` · Introuvable | `introuvable` | Oui |  |
| `suspendu-admin` · Suspendu admin | `suspendu-admin` | Oui |  |
| `suspendu-ferme` · Suspendu fermé | `suspendu-ferme` | Oui |  |
| `suspendu-joueur` · Suspendu joueur | `suspendu-joueur` | Oui |  |

<a id="joueur-badges-revue"></a>

## Fiche joueur et armoire

[Maquette](../ecrans/joueur-badges/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `armoire-admin` · Armoire admin | **À produire** | — |  |
| `classement-passes` · Classement passes | **À produire** | — |  |
| `joueur-debut` · Joueur début | **À produire** | — |  |
| `joueur-rien` · Joueur rien | **À produire** | — |  |
| `armoire` · Armoire à badges | `armoire` | Oui | Les badges obtenus et la progression sont séparés. Les quatre badges liés aux jours de présence restent à décider. Le catalogue est différent de la maquette. |
| `armoire-vide` · Armoire vide | `armoire-vide` | Oui |  |
| `classement-buts` · Classement buts | `classement-buts` | Oui |  |
| `classement-victoires` · Classement victoires | `classement-victoires` | Oui |  |
| `joueur` · Fiche joueur | `joueur` | Oui | Les périodes, totaux et résultats figurent sur la page longue. Le portrait et les distinctions dépendent du profil fictif. |
| `joueur-carriere` · Joueur carriere | `joueur-carriere` | Oui |  |

<a id="licences-revue"></a>

## Licences et dépenses

[Maquette](../ecrans/licences/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `a-jour` · A jour | **À produire** | — |  |
| `impayes` · Impayés | **À produire** | — |  |
| `licence-seule` · Licence seule | **À produire** | — |  |
| `panne` · Panne | **À produire** | — |  |
| `sans-saison` · Sans saison | **À produire** | — |  |
| `licences` · Licences et dépenses | `licences` | Oui | Filtres, suivi par membre et ajout de dépense restent visibles. Les cases ont pris la forme de boutons. Les données de paiement sont fictives. |
| `vide` · Vide | `licences-vide` | Oui |  |

<a id="matchs-revue"></a>

## Création et modification des matchs

[Maquette](../ecrans/matchs/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `carnet-vide` · Carnet vide | `carnet-vide` | Oui |  |
| `entre-nous` · Entre nous | `entre-nous` | — |  |
| `equipes` · Équipes adverses | `equipes` | Oui | Recherche et ajout restent disponibles. Le bouton d’ajout occupe le bas de l’écran. |
| `evenement` · Événement | `evenement` | — |  |
| `importer` · Importer | `importer` | Oui |  |
| `importer-faux` · Importer faux | `importer-faux` | — |  |
| `importer-lu` · Importer lu | `importer-lu` | — |  |
| `modifier` · Modifier un match | `modifier` | Oui | Le maillot reste choisi lors du changement de lieu. Le compteur de convoqués est rétabli dans la section Convocations. Le test modifie la limite de 16 à 15 et vérifie la valeur envoyée. |
| `modifier-evenement` · Modifier un événement | `modifier-evenement` | Oui | Différence voulue. Le choix de la saison est rétabli au-dessus du titre. Le test change la saison puis vérifie la valeur enregistrée par le dépôt fictif. |
| `nouveau` · Créer un match | `nouveau` | Oui | Le type, l’adversaire, le lieu, les maillots et la date sont regroupés. Le nombre de maillots dépend de la configuration du club. |
| `nouveau-rempli` · Nouveau rempli | `match-creer` | Oui | Le formulaire est montré en entier. Espace et nombre de maillots peuvent changer. Le contrôle de l’heure reste à cinq minutes. |
| `passe` · Match passé | `passe` | Oui | La saisie du résultat et l’import sont accessibles. Les dispositifs proposés proviennent de l’application. Import à vérifier sur téléphone. |
| `passe-compo` · Passé composition | `passe-compo` | — |  |
| `passe-rempli` · Passé rempli | `passe-presents` | — |  |
| `stades` · Stades | `stades` | Oui | Le choix par onglet et la création sont conservés. Le jeu d’essai contient moins de stades que la maquette. |

<a id="notifier-revue"></a>

## Envoi de notifications

[Maquette](../ecrans/notifier/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `quelques-uns` · Quelques uns | **À produire** | — |  |
| `trop-long` · Trop long | **À produire** | — |  |
| `rempli` · Rempli | `notifier-rempli` | Oui |  |
| `vide` · Envoi d’une notification | `notifier` | Oui | Titre, message, destinataires, recherche et bouton d’envoi sont présents. Aucun envoi réel. |

<a id="parametres-notifications-revue"></a>

## Paramètres et notifications

[Maquette](../ecrans/parametres-notifications/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `parametres-coupees` · Parametres coupées | **À produire** | — |  |
| `calendrier` · Calendrier | `calendrier-feuille` | Oui |  |
| `installer` · Installer | `installer` | Oui |  |
| `notifications` · Notifications | `notifications` | Oui | Le rangement par statut et la suppression sont visibles. La corbeille remplace le libellé de suppression. Les réponses rapides sont affichées pour les événements concernés. |
| `notifications-menage` · Notifications suppression | `notifications-effacer` | Oui | Le test montre la confirmation de suppression et la maquette montre la sélection. Contrôler les deux étapes sur téléphone. |
| `notifications-panne` · Notifications panne | `notifications-panne` | Oui |  |
| `notifications-vide` · Notifications vide | `notifications-vide` | Oui |  |
| `parametres` · Paramètres | `parametres` | Oui | La navigation, le calendrier, les notifications et les pages légales restent présents. Les lignes visibles dépendent du rôle et des données disponibles. |
| `parametres-admin` · Parametres admin | `parametres-admin` | Oui |  |

<a id="profil-revue"></a>

## Profil et avatar

[Maquette](../ecrans/profil/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `avatar-barbe` · Avatar barbe | **À produire** | — |  |
| `avatar-couleur` · Avatar couleur | **À produire** | — |  |
| `avatar-coupe` · Avatar coupé | **À produire** | — |  |
| `profil-admin` · Profil admin | **À produire** | — |  |
| `profil-change` · Profil change | **À produire** | — |  |
| `profil-gardien` · Profil gardien | **À produire** | — |  |
| `profil-photo` · Profil photo | **À produire** | — |  |
| `profil-refus` · Profil refus | **À produire** | — |  |
| `avatar` · Mon avatar | `avatar` | — | La page permet de choisir peau, coupe, couleur et barbe. Le test Flutter sans rendu web montre des silhouettes. Le portrait 3D nécessite le moteur web. Ce nouvel écran n’a pas d’équivalent dans l’ancienne interface. |
| `profil` · Profil | `profil` | Oui | « Mon avatar » est bien visible quand le profil reçoit ses données. La vignette 3D est remplacée par une silhouette dans le test. Vérifier la première ouverture après migration. |
| `profil-email` · Profil e-mail | `profil-email` | Oui | Le bandeau de confirmation et les commandes de profil dépendent de l’état de l’adresse e-mail. L’avatar est simulé. |
| `profil-neuf` · Profil neuf | `profil-neuf` | Oui | Le profil a été testé avec les données d’avatar disponibles. La photo du joueur et la vignette du personnage restent distinctes. |

<a id="pronos-vote-revue"></a>

## Pronostics et votes

[Maquette](../ecrans/pronos-vote/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `prono-coupe` · Pronostic coupé | **À produire** | — |  |
| `prono-dehors` · Pronostic extérieur | **À produire** | — |  |
| `prono-nul` · Pronostic nul | **À produire** | — |  |
| `prono-perdu` · Pronostic perdu | **À produire** | — |  |
| `vote-absent` · Vote absent | **À produire** | — |  |
| `vote-tot` · Vote tot | **À produire** | — |  |
| `prono` · Pronostic | `prono` | Oui | Score, barème, historique et validation sont visibles. L’heure de fermeture et les cotes peuvent encore dépendre de paramètres enregistrés. |
| `prono-fait` · Pronostic fait | `prono-fait` | Oui |  |
| `prono-ferme` · Pronostic fermé | `prono-ferme` | Oui | La carte de pronostic est isolée dans l’essai. La page complète et son bandeau sont visibles dans la maquette. |
| `pronos` · Classement des pronostics | `pronos` | Oui | Les périodes et le classement sont accessibles. Les portraits et l’ordre des joueurs varient selon les données. |
| `pronos-vide` · Pronostics vide | `pronos-vide` | Oui |  |
| `vote` · Vote du match | `vote` | Oui | Le choix du joueur et la date de clôture sont présents. Le contenu varie avec les joueurs et les statistiques du match. |
| `vote-fait` · Vote fait | `vote-fait` | Oui |  |
| `vote-fin` · Vote fin | `vote-fin` | Oui |  |
| `vote-panne` · Vote panne | `vote-panne` | — |  |

<a id="recap-revue"></a>

## Bilan et Ballon d’or

[Maquette](../ecrans/recap/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `apercu` · Apercu | **À produire** | — |  |
| `attente` · Attente | **À produire** | — |  |
| `aucune` · Aucune | **À produire** | — |  |
| `egalite` · Égalité | **À produire** | — |  |
| `gagne` · Gagné | **À produire** | — |  |
| `gardien` · Gardien | **À produire** | — |  |
| `pas-encore` · Pas encore | **À produire** | — |  |
| `sans-but` · Sans but | **À produire** | — |  |
| `vote` · Vote | **À produire** | — |  |
| `vote-choisi` · Vote choisi | **À produire** | — |  |
| `vote-echec` · Vote échec | **À produire** | — |  |
| `vote-fini` · Vote fini | **À produire** | — |  |
| `vote-reserve` · Vote réservé | **À produire** | — |  |
| `vote-vide` · Vote vide | **À produire** | — |  |
| `badges` · Badges | `recap-badges` | Oui |  |
| `buts` · Buts | `recap-goals` | Oui |  |
| `cage` · Cage | `recap-cleanSheets` | Oui |  |
| `debut` · Bilan de saison | `recap-opening` | Oui | L’écran d’ouverture affiche l’année et les commandes de lecture. La silhouette remplace la photo dans le test. La musique et le partage sur téléphone restent à contrôler. |
| `delai` · Délai | `recap-responsiveness` | Oui |  |
| `deux-duos` · Deux duos | `recap-debut-duo` | Oui | Les deux duos et leurs trois joueurs figurent dans les deux vues. La teinte du fond diffère. |
| `duo` · Duo | `recap-duo` | Oui |  |
| `fiche` · Fiche | `recap-closing` | Oui |  |
| `homme` · Homme | `recap-motm` | Oui |  |
| `matchs` · Matchs | `recap-matches` | Oui |  |
| `onze` · Onze | `recap-xi` | Oui |  |
| `panne` · Panne | `recap-panne` | Oui |  |
| `passes` · Passes | `recap-assists` | Oui |  |
| `poste` · Poste | `recap-position` | Oui |  |
| `pourcentage` · Pourcentage | `recap-winRate` | Oui |  |
| `pronos` · Pronostics | `recap-predictions` | Oui |  |
| `resultats` · Résultats | `resultats-accueil` | Oui |  |
| `sans-badge` · Sans badge | `recap-debut-badges` | Oui |  |
| `sans-match` · Sans match | `recap-debut-winRate` | Oui |  |
| `sans-poste` · Sans poste | `recap-debut-position` | Oui |  |
| `sans-reponse` · Sans reponse | `recap-debut-responsiveness` | Oui |  |
| `serie` · Série | `recap-streak` | Oui |  |
| `supporter` · Supporter | `recap-fan` | Oui |  |
| `suspense` · Suspense | `ballon-dor-revelation` | Oui | La carte est saisie avant son ouverture. La référence la montre avec le texte et l’action. |
| `victoires` · Victoires | `recap-results` | Oui |  |
| `vote-accueil` · Vote accueil | `vote-accueil` | Oui |  |
| `vote-pour` · Vote pour | `recap-votedFor` | Oui |  |

<a id="reglages-club-revue"></a>

## Réglages du club

[Maquette](../ecrans/reglages-club/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `reglages-convocations` · Réglages convocations | **À produire** | — | Capture complète « reglages ». Quatre choix présents. Refaire au même défilement. |
| `reglages-jeux` · Réglages jeux | **À produire** | — | Capture complète « reglages ». Ordre et durée de 24 h visibles. Vérifier les modules coupés. |
| `reglages-matchs` · Réglages matchs | **À produire** | — | Capture complète « reglages ». Durée, vidéo, direct et pilote visibles. Cadrage à reproduire. |
| `reglages-minimum` · Réglages minimum | **À produire** | — |  |
| `coordonnees` · Coordonnees | `reglages-coordonnees` | Oui |  |
| `invitation` · Invitation | `reglages-invitation` | Oui | Avec une invitation valide, le bloc vient après les réglages. La capture Flutter reprend tout le défilement. |
| `invitation-perimee` · Invitation périmée | `invitation-perimee` | — | Le message d’expiration et le renouvellement remontent au-dessus des autres réglages. |
| `reglages` · Réglages du club | `reglages` | Oui | 13 choix restent sur les 70 du catalogue. Les 57 autres ont été supprimés du nouvel écran administrateur. Aucun menu avancé ne les reprend. Les données existantes restent intactes. |

<a id="reglages-notifications-revue"></a>

## Préférences de notification

[Maquette](../ecrans/reglages-notifications/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `bloquees` · Bloquées | **À produire** | — |  |
| `indisponibles` · Indisponibles | **À produire** | — |  |
| `moins` · Moins | **À produire** | — |  |
| `admin` · Préférences de notification | `notifs-admin` | Oui | Le test d’envoi et les préférences personnelles sont conservés. Elles sont distinctes des 57 choix retirés de la gestion du club. |
| `coupees` · Coupées | `notifs-coupees` | Oui |  |
| `joueur` · Joueur | `notifs-joueur` | Oui |  |
| `pause` · Pause | `notifs-pause` | Oui |  |

<a id="saison-revue"></a>

## Saison

[Maquette](../ecrans/saison/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `bientot-finie` · Bientôt finie | **À produire** | — |  |
| `bloquee` · Bloquée | **À produire** | — |  |
| `sans-ballon` · Sans ballon | **À produire** | — |  |
| `vote-termine` · Vote terminé | **À produire** | — |  |
| `aucune` · Aucune | `saison-aucune` | Oui |  |
| `categorie` · Categorie | `saison-categorie` | Oui |  |
| `saison` · Saison | `saison` | Oui | La saison, les options du bilan et le vote sont regroupés. La nouvelle capture est plus longue que la maquette. La clôture réelle de saison n’a pas été déclenchée. |

<a id="statistiques-revue"></a>

## Statistiques

[Maquette](../ecrans/statistiques/index.html)

| Scénario | Flutter | Ancien | Observation ou contrôle restant |
|---|---|---|---|
| `stats-panne` · Statistiques panne | **À produire** | — |  |
| `equipe` · Statistiques de l’équipe | `equipe` | Oui | Le graphique des résultats et les buts restent accessibles. La légende de l’écart de buts a été corrigée pour le texte doublé sur petit écran. |
| `equipe-debut` · Équipe début | `equipe-vide` | Oui |  |
| `stats` · Statistiques des joueurs | `stats` | Oui | Le tri sur les colonnes est conservé. Les intitulés remplacent les abréviations. Les portraits dépendent des données. Le tableau défile horizontalement. |
| `stats-buts` · Statistiques buts | `stats-buts` | Oui |  |
| `stats-vide` · Statistiques vide | `stats-vide` | Oui |  |

