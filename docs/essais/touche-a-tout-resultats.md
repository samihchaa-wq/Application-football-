# Le touche à tout : résultats

Essai du 28 décembre 2026, sur la copie locale seulement, avec deux faux clubs (un par design). Consignes : [touche-a-tout.md](touche-a-tout.md).

## Corrigé, avec un essai qui échouait avant

- **Limite de l'effectif** (les deux designs). « 16 » tapé sans se presser enregistrait d'abord « 1 » : 11 joueurs sur 12 passaient en liste d'attente et leur notification partait. La limite part maintenant en quittant le champ, avec Entrée, ou 3 secondes après la dernière touche. Une relecture de l'écran n'efface plus ce qu'on tape.
- **Ancien lien du direct** (`/matches/…/live`), ouvert appli fermée : la page restait vide, dans le nouveau design. Elle s'ouvre maintenant à chaque fois.

## Sans retour en arrière

| Bêtise | L'appli prévient ? | Proposition |
|---|---|---|
| Match annulé par erreur | Non : rien ne dit que c'est définitif. Il ne reste que « Supprimer ». Réponses et pronos sont pourtant gardés. | Bouton « Remettre le match », avec un message aux joueurs. **Attend Samih.** |
| « Fin » touchée trop tôt | À moitié : « le score final est enregistré » | Bouton « Reprendre le Live » tant que le compte rendu n'est pas validé. Le serveur sait déjà le faire. **Attend Samih.** |
| « Mi-temps » touchée trop tôt | Non : le chrono saute à 45:00 | Le dire dans la question. **Attend Samih.** |
| Badge donné au mauvais joueur | Oui | Laisser |
| Vote de l'homme du match | Oui | Laisser |
| Notification envoyée à tous | Oui, avec le texte et les destinataires | Laisser |
| Match joué supprimé, compte supprimé | Oui, avec un mot à taper pour le match et pour son propre compte | Laisser |
| Code d'inscription changé, équipe adverse supprimée | Oui | Laisser |

« Remettre le match » : un seul match par jour est possible. Si un autre match a pris la date, il faudra le dire.

## Rattrapable, vérifié

Réponse Présent / Absent, prono quitté ou coupé du réseau, indisponibilité, mauvais buteur, but en trop, changement en attente, faux score validé (score, buteur et points de pronos recalculés), deux coachs sur le même match (nouveau design), invité créé deux fois (un seul reste), deuxième match le même jour et date passée (refusés), perte du réseau.

## Pas essayé

- Fin de saison, cérémonie, import d'anciens matchs.
- Envoi réel d'une photo ou d'un avatar, suppression d'un maillot.
- Suppression réelle d'un match joué, d'un compte ou d'une équipe : seules les questions ont été lues.
- Fonctions serveur qui ne démarrent pas en local : comptes, notifications sur téléphone, paiement.
- Joueur qui répond pendant que le coach change la date ; appli ouverte toute une nuit ; très grand texte ; vrai téléphone.
- Ancien design : seulement les réponses, les pronos, l'indisponibilité, l'effectif et l'ouverture du Live.
