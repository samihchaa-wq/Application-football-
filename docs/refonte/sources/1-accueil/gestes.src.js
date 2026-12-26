/* ---------- comment le corps accompagne chaque geste --------------------------------------------------
   Un geste donne des points à atteindre : un pied, un genou, les mains, l'inclinaison du buste. Le joueur y va avant que le ballon arrive, puis en revient.
   Tout est compté pour un joueur d'un mètre cinquante : r vers l'extérieur, h en hauteur, f devant lui */
const JAMBE={ /* où va la cheville, vers où pointe le genou (g), et la pointe du pied (p) */
 cuisse:{r:.11,h:.37,f:.275,gr:.1,gh:1,gf:.5,pr:.01,ph:-.075,pf:.095},
 talon:{r:.12,h:.47,f:-.34,gr:0,gh:-1,gf:.35,pr:0,ph:-.096,pf:-.072},
 pose:{r:.10,h:.35,f:.41,gr:.14,gh:0,gf:1,pr:.01,ph:.045,pf:.112}};
/* le ballon vu du joueur : à sa droite, en hauteur (son centre), devant lui */
const vuDe=(c,j,s)=>{const b=c.b,X=(b.x-j.x)/s,Z=(b.y-j.y)/.5/s,C=Math.cos(j.d),S=Math.sin(j.d);return[Z*C-X*S,(b.z+.14*c.Tj)/s,X*C+Z*S]};
function posture(c,j,o){
  o.be=o.ga=o.te=o.tp=o.ro=o.acc=o.ep=o.eg=0;const L=j.ge;if(!L||!L.length)return;
  const t=c.t,B=vuDe(c,j,o.s),ja=[{w:0},{w:0}],ma=[{w:0},{w:0}],aller=(k,x,w)=>o[k]=lerp(o[k],x,w);
  /* deux gestes de suite peuvent demander la même jambe : elle passe de l'un à l'autre sans à-coup */
  const vers=(T,g,w,q)=>{const J=T[g>0?1:0];if(w<=.001)return;if(!J.w)Object.assign(J,q,{w});else{for(const k in q)J[k]=lerp(J[k],q[k],w);J.w=Math.max(J.w,w)}};
  const mains=(w,r,h,f)=>{for(const g of[-1,1])vers(ma,g,w,{r,h,f})};
  for(const e of L){
   const arr=e.tc-t,q=t-e.tc,f=t-e.tf,G=PF.touches[e.n];
   /* de 0 à 1 : il se prépare a secondes avant de toucher, et revient plus ou moins vite (v) */
   const w=(a,v=8)=>arr>0?1-smooth(.02,a,arr):f<0?1:relache(f,v*1.7);
   const n=e.n,g=e.g;
   if(n==='main'||n==='leve'){ /* ramassage, traité plus bas */ }
   else {
    const k=w(G.av),saut=G.saut||0,appui=G.tient?PF.appui(e,t):{h:0,cote:0};
    const bras=(large=.44)=>mains(k,large,.84,.04);
    if(saut){
     const duree=Math.sqrt(2*saut/10);
     o.y+=Math.max(0,saut-5*q*q);
     o.acc+=.08*(1-smooth(0,.13,Math.abs(Math.abs(q)-duree-.07)));
    }
    if(n==='cuisse'){vers(ja,g,k,JAMBE.cuisse);aller('be',-.13,k)}
    else if(n==='talon'||n==='talonSaute'){
     vers(ja,g,k,JAMBE.talon);aller('be',.36,w(.43,6));aller('te',.10,k);bras()}
    else if(n==='epaule'||n==='opposee'){
     o.eg=g;aller('ga',-g*.18,k);aller('ep',1,k);aller('ro',-g*.26,k);
     if(n==='opposee'){o.hd=lerp(o.hd||0,-g*.85,k);bras()}}
    else if(G.nuque){
     aller('be',1.08,k);aller('te',1.22,k);aller('tp',.60,k);
     aller('ga',g*appui.cote*.9,k);aller('acc',.05-appui.h,k);mains(k,.37,.83,-.04)}
    else if(n==='front'||n==='tete'||n==='teteSautee'){
     aller('tp',n==='front'?-.67:-.12,k);aller('te',.14,k);
     if(n==='front'){aller('acc',-appui.h,k);bras()}
     else o.hoche=(o.hoche||0)+.33*k*smooth(-.1,.04,q)}
    else if(n==='poitrine'){
     aller('be',-.16,k);aller('te',-.25,k);aller('tp',.29,k);bras(.49)}
    else if(n==='genoux'){
     aller('acc',.13-appui.h,k);aller('be',-.19,k);bras();
     for(const side of [-1,1])vers(ja,side,k,{...JAMBE.cuisse,r:.21,h:.12+appui.h,f:.06,gr:.36,gh:.4,gf:1,ph:0})}
    else if(G.tour&&q>=0&&e.T){
     const p=clamp(q/e.T),autre=n==='hop'||n==='crossover';
     const a=TAU*G.tour*p-PI/2,r=.206;
     const side=autre?-g:g,poids=smooth(0,.13,p)*(1-smooth(.79,1,p));
     const bond=n==='doubleTour'?.34:autre?.20:.09;
     o.y+=bond*Math.sin(PI*p)**2;
     if(n==='crossover')vers(ja,g,poids,{...JAMBE.cuisse,r:.04,h:.39,f:.31});
     vers(ja,side,poids,{r:B[0]*side+Math.cos(a)*r,h:B[1]+Math.sin(a)*r-o.y-.02,
      f:B[2]-.09,gr:.5,gh:.35,gf:1,pr:.01,ph:-.028,pf:.12});
     o.ga-=side*.15*Math.sin(PI*p);mains(poids,.43,.84,.04)}
    else if(!G.simple){
     const interne=n==='interieur'||n==='poseInterne',externe=n==='exterieur'||n==='poseExterne';
     const lateral=n==='ciseau'||n==='pivot',velo=n==='bicyclette',scorpion=n==='scorpion';
     const angle=interne?1.14:externe?-.7:n==='foulard'?-.96:0;
     const pr=Math.sin(angle)*.12,pf=Math.cos(angle)*.12,ph=n==='pichenette'?.078:0;
     const jambe={r:G.v-pr*.68,h:G.z-saut-.08+appui.h-ph,f:G.u-pf*.72,gr:.26,gh:.5,gf:1,pr,ph,pf};
     if(n==='pigeon'||n==='clipper'||scorpion)Object.assign(jambe,{gh:-1,gf:.32,pf:-.09,f:G.u+.09,ph:-.04});
     if(n==='foulard'||n==='clipper')jambe.gf=-.5;
     vers(ja,g,k,jambe);
     aller('ga',-g*(lateral?.72:.12),k);
     aller('be',velo?-1.38:scorpion?1.18:n==='pigeon'?.39:n==='volee'?-.34:-.08,k);
     if(n==='aveugle')o.hd=lerp(o.hd||0,-g*1.08,k);
     if(n==='pivot')o.d+=g*.56*k*Math.sin(6*q);
     if(velo||scorpion||lateral){
      aller('te',velo?-.85:scorpion?.74:0,k);aller('tp',velo?-.5:scorpion?.58:0,k);
      vers(ja,-g,k,{...JAMBE.cuisse,h:scorpion?.69:.52-.22*Math.sin(q*9),f:scorpion?-.38:.34});
     }
     bras();
    }
   }
   if(e.n==='main'){ /* il se baisse, prend le ballon, se relève, le lâche */
    const p=(t-e.t0)/e.d,k=smooth(.02,.34,p)*(1-smooth(.44,.76,p)),m=f<0?smooth(.04,.32,p):Math.exp(-11*f);
    aller('be',1.25,k);aller('acc',.28,k);aller('te',1.15,k);aller('tp',.35,k);
    for(const g of[-1,1]){const l=f<0?0:Math.min(1,f*9)*.12;vers(ma,g,m,{r:B[0]*g+.135+l,h:f<0?B[1]:.93,f:f<0?B[2]-.03:.27})}}
   else if(e.n==='leve'){ /* la semelle sur le ballon, il le ramène, glisse le pied dessous et le remonte */
    const p=(t-e.t0)/e.d,k=f<0?smooth(0,.20,p):Math.exp(-10*f),so=smooth(.62,.80,p),re=smooth(.86,1,p);
    vers(ja,e.g,k,{r:.10,h:lerp(lerp(.335,.045,so),.20,re),f:lerp(lerp(B[2]-.05,.02,so),.16,re),gr:.14,gh:.25,gf:1,pr:.01,ph:lerp(-.02,.0,so),pf:.12});aller('te',.18,k);aller('tp',.18,k)}}
  if(ja[0].w||ja[1].w)o.jb=ja;if(ma[0].w||ma[1].w)o.ma=ma;
}
