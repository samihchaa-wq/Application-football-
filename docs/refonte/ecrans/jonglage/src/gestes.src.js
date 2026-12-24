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
   if(e.n==='cuisse'){vers(ja,e.g,w(G.av),JAMBE.cuisse);aller('be',-.13,w(G.av+.1))}
   else if(e.n==='talon'){vers(ja,e.g,w(G.av),JAMBE.talon);aller('be',.36,w(G.av+.16,6));aller('te',.10,w(.4,6))}
   else if(e.n==='epaule'){const k=w(.20,9),creux=arr>0?smooth(.44,.26,arr)*(1-k):0;o.eg=e.g;aller('ga',-e.g*.20,k);o.ga+=e.g*.10*creux;aller('ep',1,k);aller('ro',-e.g*.26,w(.34,7));o.acc+=.035*creux}
   else if(e.n==='nuque'){
    const k=w(G.av,7.5),am=q>0?Math.exp(-6*q)*Math.sin(Math.min(PI,q*9))*.06:0,el=f<0?smooth(.16,0,-f)*.05:0;
    aller('be',1.08,k);aller('te',1.22,k);aller('tp',.60,k);aller('acc',.05,k);o.acc+=am+el;mains(k*.95,.37,.83+Math.sin(t*5.2+o.id)*.018,-.04)}
   else if(e.n==='pose'){
    const k=w(G.av,9),am=q>0?Math.exp(-6*q)*Math.sin(Math.min(PI,q*9))*.10:0,el=f<0?smooth(.16,0,-f)*.03:Math.exp(-9*f)*-.10;
    vers(ja,e.g,k,Object.assign({},JAMBE.pose,{h:JAMBE.pose.h-am-el}));aller('be',-.09,k)}
   else if(e.n==='tour'&&q>=0&&e.T){ /* le pied fait le tour du ballon : par l'extérieur, au-dessus, par l'intérieur, et revient dessous */
    const p=clamp(q/e.T),u=p<.36?.5*Math.pow(p/.36,.9):.5+.5*(1-Math.pow(1-clamp((p-.36)/.42),1.7)),a=-PI/2+TAU*u,k=smooth(0,.10,p)*(1-smooth(.80,1,p))*(p<1?1:0),R=.218;
    vers(ja,e.g,k,{r:B[0]*e.g+Math.cos(a)*R,h:B[1]+Math.sin(a)*R-.02,f:B[2]-.05,gr:.5,gh:.35,gf:1,pr:.01,ph:-.028,pf:.12});o.ga-=e.g*.16*Math.sin(PI*p);o.be-=.06*Math.sin(PI*p);o.y+=.055*Math.sin(PI*clamp(p*1.25))}
   else if(e.n==='main'){ /* il se baisse, prend le ballon, se relève, le lâche */
    const p=(t-e.t0)/e.d,k=smooth(.02,.34,p)*(1-smooth(.44,.76,p)),m=f<0?smooth(.04,.32,p):Math.exp(-11*f);
    aller('be',1.25,k);aller('acc',.28,k);aller('te',1.15,k);aller('tp',.35,k);
    for(const g of[-1,1]){const l=f<0?0:Math.min(1,f*9)*.12;vers(ma,g,m,{r:B[0]*g+.135+l,h:f<0?B[1]:.93,f:f<0?B[2]-.03:.27})}}
   else if(e.n==='leve'){ /* la semelle sur le ballon, il le ramène, glisse le pied dessous et le remonte */
    const p=(t-e.t0)/e.d,k=f<0?smooth(0,.20,p):Math.exp(-10*f),so=smooth(.62,.80,p),re=smooth(.86,1,p);
    vers(ja,e.g,k,{r:.10,h:lerp(lerp(.335,.045,so),.20,re),f:lerp(lerp(B[2]-.05,.02,so),.16,re),gr:.14,gh:.25,gf:1,pr:.01,ph:lerp(-.02,.0,so),pf:.12});aller('te',.18,k);aller('tp',.18,k)}}
  if(ja[0].w||ja[1].w)o.jb=ja;if(ma[0].w||ma[1].w)o.ma=ma;
}
