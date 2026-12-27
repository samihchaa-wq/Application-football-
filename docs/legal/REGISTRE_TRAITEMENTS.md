# Registre des traitements (article 30 du RGPD)

Projet rédigé le 01/12/2026 pour l'audit L04. **À relire et valider par l'éditeur** : les durées et les destinataires sont tirés de la politique de confidentialité (`lib/features/legal/domain/legal_documents.dart`) et des migrations ; rien n'a été vérifié chez les prestataires eux-mêmes. À mettre à jour à chaque nouveau traitement ou prestataire.

**Éditeur** : Samih Chaa, entrepreneur individuel (nom commercial « Petit Filet »), SIREN 133 091 215, Bruguières. Contact : samihchaa@hotmail.com. Pas de délégué à la protection des données (non obligatoire ici).

## Partie A. L'éditeur agit comme responsable de traitement

| N° | Traitement | Finalité | Base légale | Personnes | Données | Destinataires | Durée | Sécurité |
|---|---|---|---|---|---|---|---|---|
| A1 | Comptes | Connexion, identification, récupération de compte | Contrat (CGU) | Membres | Prénom, nom, identifiant, e-mail, photo (facultative), avatar (facultatif), déclaration d'âge, date et version d'acceptation des CGU | Supabase (Paris), Brevo (e-mails) | Compte supprimé après 3 ans sans connexion ; preuve d'acceptation gardée 5 ans | Mots de passe hachés, connexion chiffrée, cloisonnement par club (RLS) |
| A2 | Sécurité et journaux | Prévenir les abus, dépanner | Intérêt légitime | Membres | IP, dates de connexion, erreurs | Supabase, Cloudflare | 7 à 90 jours | Accès limité à l'éditeur |
| A3 | Facturation et abonnement des clubs | Facturer, encaisser, suivre les paiements | Contrat, obligation légale (comptabilité) | Personne qui paie pour le club | Nom du contact, e-mail, adresse du club, montants, factures | Stripe (carte), Supabase | Factures : 10 ans (obligation comptable) | Aucune donnée de carte chez l'éditeur (Stripe) |
| A4 | Sauvegardes | Reprise après incident | Intérêt légitime | Tous | Copie chiffrée de la base | Coffre privé de sauvegarde | 90 jours (30 dernières copies) | Chiffrement par phrase secrète |
| A5 | Notifications | Prévenir des matchs | Consentement | Membres | Adresse technique d'envoi du navigateur, historique | Service de notification du navigateur (Google, Apple, Mozilla) | Historique 90 jours | Messages chiffrés |
| A6 | Journal des actions de l'éditeur | Traçabilité des actions sensibles | Intérêt légitime | Clubs | Qui a fait quoi, quand | Supabase | À fixer (non écrit dans les textes) | Lecture réservée à l'éditeur |
| A7 | Jours d'ouverture | Badges « jours sur l'appli », gestes de l'avatar, moyenne de visites par club | Intérêt légitime | Membres | Date des jours où l'appli est ouverte (ni heure, ni contenu) | Supabase | Tant que le compte existe | Personne ne lit les jours d'un membre dans l'appli ; l'éditeur ne voit que des totaux par club |

## Partie B. L'éditeur agit comme sous-traitant du club

Le club est responsable de traitement (accord art. 28 : texte « Accord sur le traitement des données »).

| N° | Traitement | Finalité | Personnes | Données | Durée |
|---|---|---|---|---|---|
| B1 | Effectif et vie du club | Organiser matchs et effectif | Joueurs, membres, invités sans compte | Nom, photo, téléphone (facultatif), rôle, participations, statistiques | Tant que le club est abonné + 3 ans |
| B2 | Disponibilités et absences | Composer les équipes | Joueurs | Périodes d'absence, motif (facultatif depuis l'audit L03) | Idem |
| B3 | Pronostics, votes, badges | Animation | Membres | Pronostics, votes de l'homme du match (jamais publics ; chaque joueur voit dans son récap pour qui il a le plus voté et qui a le plus voté pour lui), badges | Idem |
| B4 | Compétitions et calendrier | Planning | Joueurs | Matchs, compositions, résultats | Idem |

Sous-traitants ultérieurs de l'éditeur : Supabase (hébergement, Paris ; assistance depuis Singapour et les États-Unis, clauses contractuelles types), Cloudflare (mise en ligne), GitHub (code et sauvegardes), Brevo (e-mails, France), Stripe (paiement), Google (polices de secours).

## Transferts hors Union européenne

Supabase (assistance), Cloudflare, GitHub, Google, Stripe : États-Unis ou autres pays, encadrés par les clauses contractuelles types ou le cadre UE–États-Unis, selon le prestataire (voir politique de confidentialité).

## Points ouverts

- Durée de conservation du journal des actions de l'éditeur (A6) à décider.
- Les durées de A4 (90 jours) sont celles écrites dans la politique ; la rétention réelle dans le coffre est de 30 copies : à comparer à la page Sauvegardes de Supabase (non vérifié).
- Registre à compléter pour chaque club qui l'exige (il reste responsable de son propre registre).
