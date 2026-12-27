# Plan de mise en ligne du nouveau design

Proposé le 24 décembre 2026. **En attente de l'accord de la personne. Pas une ligne de l'appli ne change avant.**

## L'idée

Tout ce qui arrive sur `main` est en ligne tout seul, sans validation (20 à 30 minutes ; les textes de `docs/` ne déclenchent rien). On ne remplace donc pas les écrans un par un sous les yeux des joueurs.

- Un **interrupteur par club**, « nouveau design », éteint au départ. L'ancien et le nouveau vivent côte à côte.
- On l'allume d'abord pour le **club de démonstration**, plus tard pour les vrais clubs.
- Un seul interrupteur pour toute l'appli : jamais un mélange de deux designs chez un joueur.
- **Retour en arrière** : on éteint l'interrupteur, l'ancien design revient, sans republier.
- Le nouveau design lit et écrit les mêmes données que l'ancien. Aucune donnée n'est effacée ni transformée tant que l'ancien existe.

## Les étapes (une à la fois, puis son oui)

1. **Le socle** : couleurs, police, boutons, bulles, feuilles, menu du bas, et l'interrupteur. Rien de visible pour les vrais clubs.
2. **Les écrans simples** : Paramètres, notifications, indisponibilités, réglages du club, maillots, saison, licences, abonnement, Profil.
3. **Le quotidien** : Calendrier, Statistiques, fiche joueur et badges, effectif, liste d'attente, création de match, matchs passés.
4. **Le match** : fiche, composition, Live, compte rendu, prono et vote. Le plus délicat : un match entier est joué dans le club de démonstration, à deux téléphones.
5. **L'accueil et les avatars** : jonglage, badge des jours, récap.
6. **La bascule** : le vrai club, un lendemain de match, jamais dans les 24 heures avant un match ni pendant un Live.
7. **Les écrans d'avant la connexion** (connexion, inscription, choix du club, erreurs) et l'espace gestionnaire. Personne n'a encore de club à ce moment-là : l'interrupteur ne peut pas les couvrir, ils passent donc pour tout le monde en même temps que la bascule.
8. **Le ménage** : deux semaines sans souci plus tard, on enlève l'ancien design et les réglages supprimés.
9. **La page vitrine**, quand la personne le dira.

## À chaque étape

- Tous les contrôles automatiques de l'appli au vert, plus un essai de chaque écran repris : joueur et responsable, petit téléphone, grand texte, noms longs.
- **Sur tous les appareils** (demandé par la personne) : iPhone, Android, tablette et ordinateur, du petit écran de 320 points au grand, debout et couché ; navigateurs Safari, Chrome, Firefox et Edge ; appli installée ou ouverte dans le navigateur. Un appareil trop faible pour la 3D reçoit l'avatar en image fixe, sans rien perdre d'autre.
- Photo de la maquette et photo du vrai écran côte à côte.
- Essai sur de vrais appareils avant la bascule : l'iPhone de la personne, et au moins un Android prêté par un joueur. Le reste est simulé.
- La personne essaie sur son iPhone, dans le club de démonstration, puis dit oui.

## Risques connus

- **Poids** : deux designs côte à côte alourdissent l'appli, et la publication se bloque au-delà d'une limite. Mesurer dès l'étape 1 ; charger le nouveau design à part si besoin. La 3D des avatars (environ 550 Ko avant compression) ne se charge que sur l'accueil et Profil.
- **Avatars 3D** : dessinés avec un autre outil que l'appli. À essayer tôt sur un vrai iPhone, dès l'étape 1, avant de bâtir l'accueil dessus. Secours prévu : l'avatar en image fixe.
- **Réglages supprimés** : regardé le 24 décembre 2026, aucun club n'a choisi une valeur contraire à la règle fixe. À revérifier avant l'étape 8.
- **Jours d'ouverture** : l'appli les compte déjà ; il faut la laisser lire le total de chaque joueur, et l'écrire dans les textes légaux. Vérifié : oui, tout changement de fond du texte redemande l'accord de chaque membre. À faire juste avant d'allumer un vrai club.
- **Correctifs pendant le chantier** : un défaut trouvé dans l'ancien design se corrige dans les deux.

## Défauts d'aujourd'hui que le nouveau design répare

- Compte rendu : un joueur convoqué ne peut pas être retiré.
- Page Invités : aucun bouton n'y mène. Proposé : ne pas la refaire.
