/* La pelouse de l'accueil : les petits outils partagés par les fichiers de ce dossier.
   terrain.js : où va chacun, et ce que montre la pelouse ; horloge.js : pendant le match ; scene3d.js : le dessin ;
   pont.js : ce que l'appli demande. trois.js : la bibliothèque Three.js (licence MIT).
   Les joueurs et leurs gestes viennent de web/avatars/equipe.js, fait dans docs/refonte/sources/avatars. */
(function(){
const PF=window.PF=window.PF||{};
/* le dossier de ces fichiers */
PF.ici=(document.currentScript&&document.currentScript.src||"").replace(/[^/]*$/,"");
PF.still=matchMedia('(prefers-reduced-motion:reduce)').matches;
PF.Spring=class{constructor(x=0,k=170,c=18){this.x=x;this.v=0;this.t=x;this.k=k;this.c=c}set(x){this.x=this.t=x;this.v=0}
  step(dt){const n=Math.max(1,Math.ceil(dt/.008)),h=dt/n;for(let i=0;i<n;i++){this.v+=((this.t-this.x)*this.k-this.v*this.c)*h;this.x+=this.v*h}return this.x}};
PF.lerp=(a,b,t)=>a+(b-a)*t;PF.clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x));PF.smooth=(a,b,x)=>{const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)};
/* les boutons ronds, aux quatre coins du cercle : du bord à leur milieu, leur demi-hauteur, leur mot sous ce milieu */
PF.rac={x:36,y:32,mot:23};
PF.zone={x:0,y:0,w:0,h:0};PF.rect=()=>PF.zone;
})();
