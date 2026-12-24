/* Profil (15), avec l'avatar : celui qui jongle sur l'accueil. */
(function(){
const {ico,$,$$}=PF,stage=()=>$('#stage');
let E={};
/* ================= ce qu'on peut choisir ================= */
const NOIR='#2a1f1a';
const PEAUX=['#f8dcc4','#f1c39c','#dba278','#c98c61','#a8704a','#875336','#643b26','#472a1c'].map((v,i)=>[v,`Teinte ${i+1} sur 8`]);
const COUPES=[[2,'Rasé'],[11,'Très court'],[0,'Court'],[10,'Mèche'],[1,'Bouclé'],[4,'Afro'],[9,'Locks'],[8,'Crête'],[5,'Long'],[3,'Queue'],[7,'Chignon'],[6,'Bandeau']];
const TEINTES=[['#1c1614','Noir'],['#3a2417','Brun'],['#6b4023','Châtain'],['#c9963f','Blond'],['#ecd08a','Blond clair'],['#b04a22','Roux'],['#8d8d8d','Gris'],['#e9e6df','Blanc']];
const BARBES=[[0,'Sans'],[1,'Naissante'],[2,'Moustache'],[3,'Bouc'],[4,'Complète']];
const CHOIX={peau:['Peau',PEAUX],cf:['Coupe',COUPES],ch:['Couleur',TEINTES],ba:['Barbe',BARBES]};
const LUI={peau:'#dba278',cf:0,ch:'#1c1614',ba:4};
const pareil=(a,b)=>Object.keys(CHOIX).every(k=>a[k]===b[k]);

/* ================= Profil ================= */
const CH=[['prenom','Prénom','given-name'],['nom','Nom','family-name'],['surnom','Surnom (optionnel)','nickname'],['tel','Téléphone (optionnel)','tel']];
/* deux visages possibles : son image (gardée avec son fond, ou sans fond avec le maillot du club) ou son avatar. Sans choix : les initiales */
const TYPES=[['image','Mon image'],['avatar','Mon avatar']];
const image=k=>k==='avatar'?'<canvas class="av ph" aria-hidden="true"></canvas>':k&&E.photo?PHOTO('Karim Benali','KB',E.photo==='simple'):'<i class="av">KB</i>';
const nomme=()=>`${E.v.prenom} ${E.v.nom}`;
const profil=()=>({titre:'Profil',retour:()=>change()?quitte(()=>PF.toast('Revient en arrière, comme aujourd’hui.')):PF.toast('Revient en arrière, comme aujourd’hui.'),
 corps:(E.mail==='attente'?`<section class="bloc av2">${ico('mail')}<p>Confirme ton e-mail pour pouvoir retrouver ton compte.</p><button class="noir" data-f="mail" type="button">Voir</button></section>`:'')
 +`<section class="bloc bu pf-moi" aria-label="Toi"><div class="ligne">${image(E.type)}<span><strong>${nomme()}</strong><small>@karim.benali</small><small>${E.admin?'Admin':'Joueur'}</small></span></div>
  <ul class="lignes"><li></li>${PF.ligne({ico:'photo',nom:'Insérer une image',f:'photo'})}${PF.ligne({ico:'palette',nom:'Personnaliser mon avatar',dit:E.hasard?'Tiré au hasard pour toi. Il jongle sur l’accueil.':'Il jongle sur l’accueil.',f:'avatar'})}</ul>
  <div class="pf-image"><h3 id="pf-i">Choisir ce qui apparaît</h3><div class="pf-g t2" role="group" aria-labelledby="pf-i">${TYPES.map(([k,n])=>`<button class="pf-t" data-f="type" data-v="${k}" aria-pressed="${E.type===k}" type="button"><span class="pf-v">${k==='avatar'||E.photo?image(k):ico('ajouter')}</span><span>${n}</span></button>`).join('')}</div></div></section>`
 +PF.bulle('Mes informations',`<div class="dans pf-champs">${CH.map(([id,nom,remplir])=>PF.champ({id,nom,remplir,valeur:E.s[id],type:id==='tel'?'tel':'text',aide:id==='tel'?'Visible seulement par les administrateurs du club.':''})).join('')}</div>`)
 +PF.bulle('Mon compte',`<ul class="lignes">${PF.ligne({ico:'mail',nom:'E-mail',dit:E.mail?'karim@exemple.fr':'Pour retrouver ton compte si tu perds ton mot de passe.',etat:{attente:'À confirmer',ok:'Confirmé'}[E.mail]||'Ajouter',f:'mail'})}${PF.ligne({ico:'cle',nom:'Changer le mot de passe',f:'passe'})}</ul>`)
 +PF.bulle('Mes données',`<ul class="lignes">${PF.ligne({ico:'telecharger',nom:'Télécharger mes données',f:'donnees'})}${PF.ligne({ico:'poubelle',nom:'Supprimer mon compte',f:'supprime'})}</ul>`),
 apres(F){PF.visages($$('canvas.av',F).map(c=>[c,E.a]));bas()}});
const change=()=>CH.some(([k])=>E.s[k].trim()!==E.v[k]);
/* « Enregistrer » arrive en bas dès qu'une information change, et repart quand il n'y a plus rien à enregistrer */
function bas(){const f=$('.ecr',stage()),r=$('.rep',f),o=change();if(o===!!r)return;
 if(r)r.remove();else{const n=document.createElement('section');n.className='bloc rep';n.innerHTML='<button class="rouge" data-f="enregistre" type="button">Enregistrer les modifications</button>';f.append(n);PF.anime(n,[{opacity:0,transform:'translateY(30px)'},{opacity:1,transform:'none'}])}
 const m=$('.rep',f);stage().style.setProperty('--bas',62+(m?m.offsetHeight:0)+'px')}
addEventListener('input',e=>{const c=e.target.closest&&e.target.closest('.pf-champs .champ');if(!c)return;E.s[c.dataset.c]=e.target.value;bas()});
PF.geste('enregistre',()=>{
 const lettres=/^[\p{L}\p{M}' ’-]+$/u,s={};let ko=0;for(const[k]of CH)s[k]=E.s[k].trim();
 for(const k of['tel','surnom','nom','prenom']){const f=k==='tel'?(s.tel&&!/^\+?[\d\s.]{6,20}$/.test(s.tel)?'Numéro invalide : chiffres, espaces et « + » uniquement.':''):!s[k]?(k==='surnom'?'':'Ce champ est obligatoire.'):lettres.test(s[k])?'':'Uniquement des lettres : ni emoji, ni chiffre, ni symbole.';PF.faute(k,f);if(f)ko=1}
 if(ko)return;E.v=s;E.s={...s};document.activeElement&&document.activeElement.blur();PF.redessine();PF.toast('Profil enregistré.')});
const quitte=f=>PF.question('Quitter sans enregistrer&nbsp;?','Tes changements seront perdus.','Quitter',f,'Rester');

/* choisir ce qui apparaît : ça change tout de suite, partout. Sans image, « Mon image » propose d'en insérer une */
const DIT={image:'Ton image s’affiche partout.',avatar:'Ton avatar s’affiche partout.'};
PF.geste('type',b=>{const k=b.dataset.v;if(k===E.type)return;if(k==='image'&&!E.photo)return inserer();E.type=k;PF.redessine();PF.toast(DIT[k])});
/* insérer une image : le téléphone ouvre les photos, puis on cadre. L'appli voit seule si l'image a un fond : sans fond, elle ajoute le maillot du club.
   Une seule image est gardée. Dans la maquette, une image avec fond et une sans fond arrivent à tour de rôle */
const inserer=()=>{E.neuve=E.photo==='simple'?'joueur':'simple';PF.ouvre(`<h2>Cadrer ton image</h2><p>${E.neuve==='simple'?'Elle sera affichée avec son fond, dans un rond.':'Elle n’a pas de fond : le maillot du club est ajouté.'}</p><div class="pf-cadre">${PHOTO('Karim Benali','KB',E.neuve==='simple')}</div><p class="pf-aide">Déplace l’image, et pince pour zoomer.</p><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="pose" type="button">Utiliser</button></div>`,1)};
PF.geste('photo',inserer);
PF.geste('pose',()=>{E.photo=E.neuve;E.type='image';PF.ferme();PF.redessine();PF.toast('Image enregistrée. Elle s’affiche partout.')});

/* l'e-mail */
const mail=()=>PF.ouvre(`<h2>Adresse e-mail</h2><p>${E.mail==='ok'?'Adresse confirmée. Si tu la remplaces, elle reste active jusqu’à la confirmation de la nouvelle.':E.mail?'Un lien t’a été envoyé. Ouvre-le pour confirmer ton adresse. Rien reçu&nbsp;? Regarde dans les courriers indésirables.':'Elle sert à retrouver ton compte si tu perds ton mot de passe. Un lien de confirmation te sera envoyé.'}</p>${PF.champ({id:'mail',nom:'Adresse e-mail',type:'email',valeur:E.mail?'karim@exemple.fr':'',remplir:'email'})}<div class="pf-mdp">${E.mail==='attente'?'':mdp()}</div><div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="envoie" type="button">${E.mail==='attente'?'Renvoyer le lien':'Envoyer le lien'}</button></div>`,1);
const mdp=()=>PF.champ({id:'mdp',nom:'Mot de passe actuel',type:'password',remplir:'current-password'});
addEventListener('input',e=>{if(e.target.id!=='c-mail'||E.mail!=='attente')return;const m=$('.pf-mdp',stage()),o=e.target.value.trim()!=='karim@exemple.fr';if(o!==!!m.innerHTML){m.innerHTML=o?mdp():'';$('.boite .rouge',stage()).textContent=o?'Envoyer le lien':'Renvoyer le lien'}});
PF.geste('mail',mail);
PF.geste('envoie',()=>{const v=PF.valeur('mail').trim().toLowerCase();if(!/^\S+@\S+\.\S+$/.test(v))return PF.faute('mail','Saisis une adresse e-mail valide.');if(E.mail==='ok'&&v==='karim@exemple.fr')return PF.faute('mail','C’est déjà l’adresse de ton compte.');if($('#c-mdp',stage())&&!PF.valeur('mdp'))return PF.faute('mdp','Saisis ton mot de passe actuel.');E.mail='attente';PF.ferme();PF.redessine();PF.toast('Lien envoyé. Ouvre-le pour confirmer ton adresse.')});

/* le mot de passe */
PF.geste('passe',()=>PF.ouvre(`<h2>Changer le mot de passe</h2>${PF.champ({id:'p0',nom:'Mot de passe actuel',type:'password',remplir:'current-password'})}${PF.champ({id:'p1',nom:'Nouveau mot de passe',type:'password',remplir:'new-password',aide:AIDE})}${PF.champ({id:'p2',nom:'Confirmation',type:'password',remplir:'off'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="modifie" type="button">Modifier</button></div>`,1));
const AIDE='12 caractères minimum, avec une majuscule (A à Z), une minuscule (a à z) et un chiffre.';
PF.geste('modifie',()=>{const[a,b,c]=['p0','p1','p2'].map(PF.valeur);if(!a)return PF.faute('p0','Saisis ton mot de passe actuel.');const f=b.length<12?'12 caractères minimum.':!/[a-z]/.test(b)?'Ajoute au moins une minuscule de a à z.':!/[A-Z]/.test(b)?'Ajoute au moins une majuscule de A à Z.':!/[0-9]/.test(b)?'Ajoute au moins un chiffre.':'';if(f)return PF.faute('p1',f);if(a===b)return PF.faute('p1','Choisis un mot de passe différent de l’ancien.');if(b!==c)return PF.faute('p2','Les deux mots de passe ne correspondent pas.');PF.ferme();PF.toast('Mot de passe modifié.')});

/* mes données */
PF.geste('donnees',()=>PF.toast('Le fichier de tes données se télécharge, comme aujourd’hui.'));
PF.geste('supprime',()=>PF.ouvre(`<h2>Supprimer ton compte&nbsp;?</h2><p>Ton compte, ta photo, tes pronostics et tes préférences seront effacés. Dans l’historique des matchs déjà joués, ton nom est remplacé par «&nbsp;Ancien joueur&nbsp;»&nbsp;; tes statistiques restent. Cette action est définitive.</p>${PF.champ({id:'mot',nom:'Écris SUPPRIMER',type:'text'})}<div class="choix"><button class="noir" data-f="non" type="button">Annuler</button><button class="rouge" data-f="efface" type="button">Supprimer</button></div>`,1));
PF.geste('efface',()=>{if(PF.valeur('mot').trim()!=='SUPPRIMER')return PF.faute('mot','Écris SUPPRIMER en majuscules.');PF.ferme();PF.toast('L’écran Connexion s’ouvre, comme aujourd’hui.')});

/* ================= Mon avatar ================= */
const grille=()=>{const k=E.o,[,L]=CHOIX[k];return`<div class="pf-g${k==='ba'?' t3':''}" data-k="${k}" role="group" aria-label="${CHOIX[k][0]}">${L.map(([v,n],i)=>`<button class="pf-t" data-f="prend" data-v="${i}" aria-pressed="${E.b[k]===v}"${k==='peau'?` aria-label="${n}"`:''} type="button"><canvas aria-hidden="true"></canvas>${k==='peau'?'':`<span>${n}</span>`}</button>`).join('')}</div>`};
/* chaque case montre sa propre tête, avec ce choix-là. Pour la peau, sans la barbe : on voit mieux la couleur */
const tetes=()=>{const L=CHOIX[E.o][1];PF.visages($$('.pf-t canvas',stage()).map((c,i)=>[c,{...E.b,...(E.o==='peau'?{ba:0}:{}),[E.o]:L[i][0]}]))};
/* son visage en grand : il change dès qu'on touche une case */
const avatar=()=>({titre:'Mon avatar',retour:()=>pareil(E.a,E.b)?PF.page(profil,-1):quitte(()=>PF.page(profil,-1)),
 corps:`<div class="pf-haut"><canvas class="pf-pre" role="img" aria-label="Ton avatar"></canvas>${PF.onglets(Object.entries(CHOIX).map(([k,[n]])=>[k,n]),E.o,'partie','og','Ce que tu changes')}</div><div class="pf-choix">${grille()}</div>`,
 bas:`<button class="rouge" data-f="garde" type="button"${pareil(E.a,E.b)?' disabled':''}>Enregistrer mon avatar</button>`,
 apres(F){PF.visages([[$('.pf-pre',F),E.b]]);tetes()}});
PF.geste('avatar',()=>{E.b={...E.a};E.o='peau';PF.page(avatar,1)});
PF.geste('partie',b=>{if(b.dataset.v===E.o)return;E.o=b.dataset.v;PF.choisit(b);const c=$('.pf-choix',stage());c.innerHTML=grille();$('.fc',stage()).scrollTop=0;tetes();PF.anime(c,[{opacity:0,translate:'0 8px'},{opacity:1,translate:'0 0'}],{duration:260})});
PF.geste('prend',b=>{E.b={...E.b,[E.o]:CHOIX[E.o][1][b.dataset.v][0]};$$('.pf-t',b.parentNode).forEach(n=>n.setAttribute('aria-pressed',n===b));PF.visages([[$('.pf-pre',stage()),E.b]]);$('.rep .rouge',stage()).disabled=pareil(E.a,E.b)});
PF.geste('garde',()=>{E.a=E.b;E.hasard=0;PF.page(profil,-1);PF.toast(E.type==='avatar'?'Avatar enregistré. Il change partout.':'Avatar enregistré. C’est lui qui jongle sur l’accueil.')});

/* ================= les situations ================= */
const V={prenom:'Karim',nom:'Benali',surnom:'',tel:'06 00 00 00 00'};
const S=(groupe,id,nom,avant,ecran,plus,dit)=>PF.situation({id,groupe,nom,avant,ecran,dit,debut(){const v={...V,...plus.v};E={photo:'joueur',type:'image',mail:'ok',a:{...LUI},b:{...plus.a||LUI},o:'peau',...plus,v,s:{...v,...plus.s}}}});
const A='Mon avatar',B='Profil';
S(A,'avatar','Couleur de peau','',avatar,{},["Nouveau. Le visage change dès que tu touches une case. C'est ce joueur qui jongle sur l'accueil.","Chaque case montre une tête avec ce choix. Ce qui est choisi est en rouge.","Rien n'est gardé tant que tu n'as pas touché « Enregistrer mon avatar »."]);
S(A,'avatar-coupe','Coupe de cheveux','',avatar,{o:'cf'},["Les douze coupes sont celles des joueurs de l'accueil."]);
S(A,'avatar-couleur','Couleur de cheveux','',avatar,{o:'ch'},["La barbe prend la même couleur que les cheveux."]);
S(A,'avatar-barbe','Barbe','',avatar,{o:'ba'},["Séparée de la coupe : on peut être rasé avec une barbe, ou l'inverse."]);
S(B,'profil','Un joueur','profil',profil,{},["Trois choses, dans l'ordre : insérer une image, personnaliser son avatar, choisir ce qui apparaît.","Avant, il fallait dire « Type joueur » ou « Autre » avant de choisir sa photo. Maintenant l'appli voit seule si l'image a un fond : sans fond, elle ajoute le maillot du club.","L'avatar jongle toujours sur l'accueil, même quand c'est ton image qui apparaît.","« Enregistrer » n'est plus coincé au milieu : il arrive en bas quand tu changes quelque chose.","Il n'y a plus quatre boutons rouges à la suite."]);
S(B,'profil-gardien','Un gardien','profil',profil,{type:'avatar',a:{...LUI,gb:1}},["Si ton club t'a noté gardien, ton avatar porte le maillot de gardien, ici et partout."]);
S(B,'profil-photo','Image avec son fond','profil',profil,{photo:'simple'},["Une image avec un fond est mise dans un rond."]);
S(B,'profil-avatar','L’avatar apparaît','profil',profil,{type:'avatar'},["L'avatar remplace l'image partout : listes, matchs, live, compte rendu, votes."]);
S(B,'profil-change','Une information changée','profil',profil,{s:{surnom:'Kiki'}},["Si tu pars sans enregistrer, l'appli te prévient, comme aujourd'hui."]);
S(B,'profil-email','E-mail à confirmer','profil-email',profil,{mail:'attente'},["Avant, c'était caché dans un bouton. C'est maintenant écrit en haut, avec quoi faire."]);
S(B,'profil-neuf','Sans image ni e-mail','profil-neuf',profil,{photo:0,type:'',hasard:1,a:{peau:'#875336',cf:9,ch:'#1c1614',ba:0},mail:'',v:{tel:''}},["Un avatar est tiré au hasard : tout le monde en a un qui jongle dès l'inscription.","Sans image ni choix, tu gardes tes initiales dans les listes. Elles viennent du nom affiché, plus du surnom."]);
S(B,'profil-admin','Un responsable','profil',profil,{admin:1},["Le même écran, avec « Admin » sous le nom. « Utilisateur » devient « Joueur »."]);
})();
