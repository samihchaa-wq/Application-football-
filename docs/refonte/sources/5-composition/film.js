/* film.js : la vidéo de la compo.
   Aucun fichier vidéo à télécharger : le stade est dessiné sur le moment (stade.js), et les photos sont celles de la page, qu'on déplace.
   Le déroulé reste celui d'aujourd'hui : l'affiche, puis le gardien, les défenseurs, les milieux, les attaquants, les remplaçants, le coach, et tout se pose sur la page.
   Tout se calcule à partir d'une seule horloge : à un instant donné, l'image est toujours la même. */
(function(){
const {$,$$,clamp}=PF,PI=Math.PI;
const doux=t=>t*t*(3-2*t),seg=(t,a,b)=>clamp((t-a)/(b-a),0,1),mi=(a,b,e)=>a+(b-a)*e,arrive=t=>1-(1-t)**3,elan=t=>{const u=t-1;return 1+2.3*u*u*u+1.3*u*u};
const LARG=74.8,LONG=110;/* la pelouse de la page, en mètres */

/* ---------- le terrain, sans la carte graphique ---------------------------------------------------------------
   Une caméra qui se penche plus ou moins : droite au-dessus, on a exactement le terrain de la page ; penchée, on est dans la tribune, derrière notre but.
   Tout est en mètres, le rond central au milieu, l'attaque vers le haut. Sert quand les animations sont réduites, ou si le téléphone refuse le grand stade */
function scene(g,C,o){
 const si=Math.sin(C.th),co=Math.cos(C.th),p=C.p,s=C.s,v=o.v,W=o.w,H=o.h;
 const P=(x,y,z=0)=>{const dx=x-C.x,dy=y-C.y,k=1/Math.max(.05,1+(dy*si-z*co)*p);return[C.cx+s*dx*k,C.cy-s*(dy*co+z*si)*k,k]};
 const pres=p*si>1e-4?C.y-.84/(p*si):-1e4,trace=L=>{L.forEach((a,i)=>{const q=P(a[0],a[1],a[2]||0);i?g.lineTo(q[0],q[1]):g.moveTo(q[0],q[1])})},poly=(L,c)=>{g.beginPath();trace(L);g.closePath();g.fillStyle=c;g.fill()};
 const sol=(x0,x1,y0,y1,c)=>{y0=Math.max(y0,pres);if(y1>y0)poly([[x0,y0],[x1,y0],[x1,y1],[x0,y1]],c)},trait=(L,c,e)=>{g.beginPath();trace(L);g.strokeStyle=c;g.lineWidth=e;g.stroke()};
 const ep=(m,x,y,min)=>Math.max(min,m*s*P(x,y)[2]);
 g.lineJoin='round';g.lineCap='butt';
 /* la nuit autour, puis la pelouse tondue en bandes, comme sur la page */
 g.fillStyle='#0b0f14';g.fillRect(0,0,W,H);if(v>.02)sol(-41,41,-60,60,'#154327');
 sol(-LARG/2,LARG/2,-LONG/2,LONG/2,'#247039');for(let k=0;k<11;k+=2)sol(-LARG/2,LARG/2,Math.max(-LONG/2,55-10.5*(k+1)),55-10.5*k,'#2b7f40');
 if(v<=.02&&o.motif){const a=P(-LARG/2,LONG/2),b=P(LARG/2,-LONG/2),e=96*o.z/o.motif.width;g.save();g.beginPath();g.rect(a[0],a[1],b[0]-a[0],b[1]-a[1]);g.clip();g.translate(a[0],a[1]);g.scale(e,e);g.fillStyle=o.motif.p||(o.motif.p=g.createPattern(o.motif,'repeat'));g.fillRect(0,0,(b[0]-a[0])/e,(b[1]-a[1])/e);g.restore()}
 /* les lignes : d'un demi-mètre vues de la tribune, plus fines vues d'au-dessus, comme sur la page */
 const q=(x0,x1,y0,y1)=>{trace([[x0,y0],[x1,y0],[x1,y1],[x0,y1]]);g.closePath()},e=mi(.17,.25,Math.min(1,v*4));
 g.beginPath();for(const y of[-52.5,0,52.5])q(-34-e,34+e,y-e,y+e);for(const x of[-34,34])q(x-e,x+e,-52.5,52.5);
 for(const c of[-1,1]){const y=(a,b)=>c>0?[a,b]:[-b,-a];q(-20.16-e,20.16+e,...y(36-e,36+e));q(-9.16-e,9.16+e,...y(47-e,47+e));for(const x of[-1,1]){q(x*20.16-e,x*20.16+e,...y(36,52.5));q(x*9.16-e,x*9.16+e,...y(47,52.5))}}
 g.fillStyle='#fff';g.fill();
 const arc=(x,y,r,a,b,n)=>{const L=[];for(let i=0;i<=n;i++){const u=mi(a,b,i/n);L.push([x+(r+e)*Math.cos(u),y+(r+e)*Math.sin(u)])}for(let i=n;i>=0;i--){const u=mi(a,b,i/n);L.push([x+(r-e)*Math.cos(u),y+(r-e)*Math.sin(u)])}poly(L,'#fff')};
 arc(0,0,9.15,0,PI,30);arc(0,0,9.15,PI,2*PI,30);const f=Math.asin(5.5/9.15);arc(0,41.5,9.15,PI+f,2*PI-f,18);arc(0,-41.5,9.15,f,PI-f,18);
 for(const[x,y,a]of[[-34,52.5,-PI/2],[34,52.5,PI],[34,-52.5,PI/2],[-34,-52.5,0]])arc(x,y,1,a,a+PI/2,5);
 for(const y of[-41.5,0,41.5]){const L=[];for(let i=0;i<14;i++)L.push([.6*Math.cos(i*PI/7),y+.6*Math.sin(i*PI/7)]);poly(L,'#fff')}
 /* un joueur vient de se poser : un cercle s'élargit dans l'herbe */
 for(const r of o.ronds){const L=[];for(let i=0;i<=30;i++)L.push([r.x+r.r*Math.cos(i*PI/15),r.y+r.r*Math.sin(i*PI/15)]);trait(L,`rgba(255,255,255,${r.a})`,2)}
 for(const m of o.ombres){const L=[];for(let i=0;i<18;i++)L.push([m.x+m.r*Math.cos(i*PI/9),m.y+m.r*.8*Math.sin(i*PI/9)]);poly(L,`rgba(4,26,12,${m.a})`)}
 if(v<=.02)return;
 /* les buts et leurs filets, le filet pare-ballons, les poteaux de corner */
 g.globalAlpha=Math.min(1,v*4);
 const but=c=>{const y=52.5*c,f=y+2.1*c,x=3.66,z=2.44,l=ep(.13,0,y,1.3);g.beginPath();for(let i=0;i<=8;i++){const u=mi(-x,x,i/8);trace([[u,y,z],[u,mi(y,f,.45),z],[u,f,0]])}for(let i=1;i<=4;i++){const w=i/4.5;trace([[-x,mi(y,f,.45+w*.55),z*(1-w)],[x,mi(y,f,.45+w*.55),z*(1-w)]]);trace([[-x,y,z*(1-w)],[-x,mi(y,f,.45+w*.55),z*(1-w)]]);trace([[x,y,z*(1-w)],[x,mi(y,f,.45+w*.55),z*(1-w)]])}g.strokeStyle='rgba(255,255,255,.38)';g.lineWidth=.8;g.stroke();
  trait([[-x,y,0],[-x,y,z],[x,y,z],[x,y,0]],'#fff',l)};
 but(1);but(-1);
 for(const x of[-34,34])for(const y of[52.5,-52.5]){trait([[x,y,0],[x,y,1.6]],'#fff',1.4);poly([[x,y,1.6],[x+.95,y,1.3],[x,y,1]],o.c)}
 g.globalAlpha=1}

/* ---------- une courbe qui passe par des points sans jamais les dépasser : la caméra ne s'arrête ni ne repart d'un coup ---------- */
function courbe(T,Y){
 const n=T.length,d=[],m=[];for(let i=0;i<n-1;i++)d.push((Y[i+1]-Y[i])/(T[i+1]-T[i]));
 for(let i=0;i<n;i++){const a=d[i-1],b=d[i];m.push(i===0||i===n-1||a*b<=0?0:2*a*b/(a+b))}
 return t=>{if(t<=T[0])return Y[0];if(t>=T[n-1])return Y[n-1];let i=0;while(t>T[i+1])i++;const h=T[i+1]-T[i],u=(t-T[i])/h,u2=u*u,u3=u2*u;return(2*u3-3*u2+1)*Y[i]+(u3-2*u2+u)*h*m[i]+(-2*u3+3*u2)*Y[i+1]+(u3-u2)*h*m[i+1]}}

/* ---------- la vidéo --------------------------------------------------------------------------------------- */
const LIGNE=[[/^GB/,'Gardien','Gardien'],[/^D/,'Défenseur','Défenseurs'],[/^M/,'Milieu','Milieux'],[/^[AB]/,'Attaquant','Attaquants']];
let V=null;
const rel=(a,b)=>{const r=a.getBoundingClientRect(),q=b.getBoundingClientRect();return{x:r.left-q.left,y:r.top-q.top,l:r.width,h:r.height,cx:r.left-q.left+r.width/2,cy:r.top-q.top+r.height/2}};
let motif=null;const herbe=n=>{if(motif)return;const m=/url\("?(data:[^")]+|[^")]+)"?\)/.exec(getComputedStyle(n).backgroundImage);if(!m)return;const i=new Image();i.onload=()=>motif=i;i.src=m[1]};

function joue(o){
 quitte();const st=$('#stage'),w=st.clientWidth,h=st.clientHeight,calme=PF.still,ter=o.ter,jeu=ter.closest('.jeu'),K=o.K,q=K.fi.quand,cote=K.dehors?1:0;herbe(ter);
 const F=document.createElement('div');F.className='film';F.setAttribute('role','dialog');F.setAttribute('aria-modal','true');F.setAttribute('aria-label','La composition en vidéo');o.teint(F);
 const coul=getComputedStyle(F).getPropertyValue('--c1')||F.style.getPropertyValue('--c1');
 F.innerHTML=`<div class="fsol"></div><canvas></canvas><section class="fp"></section><div class="faf"><div class="fa1"><h2 aria-hidden="true"></h2><div class="fq"><p class="fc1">Composition</p>${PF.ecu()}<p>${K.eq[0]}</p><span class="vs">VS</span><p>${K.eq[1]}</p></div><div class="fo2"><div><p class="fd">${q.j} ${q.d} ${q.a}</p><p class="fd">${q.h}</p><p class="fe1">${K.comp}</p><p>${K.adr}</p></div></div></div><div class="fb">${PF.ecu()}<p><span>${K.eq[cote]}</span>Le onze de départ</p><b>${o.sys}</b></div></div><button class="passe" type="button">Passer</button>`;
 F.style.visibility='hidden';st.append(F);
 let cv=$('canvas',F);const dpr=Math.min(2,devicePixelRatio||1),fa=$('.faf',F),fa1=$('.fa1',F),fb=$('.fb',F),fp=$('.fp',F),fs=$('.fsol',F),bt=$('.passe',F),tete=$('.fa1 h2',F),bas=[$('.fq',F),$('.fo2 div',F)];cv.width=w*dpr;cv.height=h*dpr;
 /* le bandeau prend la hauteur de son texte : un nom de club long passe sur deux ou trois lignes */
 const hb=fb.offsetHeight,yb=10+hb;F.style.setProperty('--hb',yb+10+'px');bt.style.top=10+(hb-44)/2+'px';fb.style.paddingRight=bt.offsetWidth+22+'px';
 const Hp=clamp(h*.3,196,236),yp=h-10-Hp;fp.style.height=Hp+'px';

 /* --- la page, dessous : où est le terrain --- */
 const rt=rel(ter,jeu),rj={l:jeu.clientWidth,h:rt.h},sP=rt.l/LARG,av=(h-10-Hp-10)-(yb+10),z0=Math.min(1,av/rj.h),haut={z:z0,x:(w-rj.l*z0)/2,y:yb+10+(av-rj.h*z0)/2};

 /* --- les joueurs, ligne par ligne --- */
 const G=[];LIGNE.forEach(([r,un,des])=>{const L=o.onze.filter(d=>r.test(d.p)).sort((a,b)=>a.x-b.x);if(L.length)G.push({t:L.length>1?des:un,L,ou:'ter'})});
 for(let i=0;i<o.banc.length;i+=8){const L=o.banc.slice(i,i+8).map(id=>({id}));G.push({t:o.banc.length>1?'Remplaçants':'Remplaçant',L,ou:'banc'})}
 if(o.coach)G.push({t:'Coach',L:[{id:o.coach[0],i:o.coach[1]}],ou:'coach'});
 const BASE=132,jou=[];
 const mesure=document.createElement('span');mesure.className='fn';mesure.style.whiteSpace='nowrap';fp.append(mesure);const mot=t=>Math.max(...t.split(/(?<=[\s-])/).map(m=>{mesure.textContent=m.trim();return mesure.getBoundingClientRect().width}));
 const lp=w-20-16,hp=Hp-38-10-10;
 for(const e of G){
  const n=e.L.length,long=Math.max(...e.L.map(a=>mot(a.id)));let c=Math.min(n,4);while(c>1&&(long>lp/c-4||n>4&&c>Math.ceil(n/2)))c--;c=Math.max(c,n>8?4:1,Math.ceil(n/3));
  let lig=Math.ceil(n/c),lc=lp/c,noms=e.L.map(a=>{mesure.textContent=a.id;return mesure.getBoundingClientRect().width>lc-6}),hn=noms.some(Boolean)?42:22,hl=hp/lig,T=Math.min(BASE,lc-8,hl-hn-6),rang=0;
  /* trop serré pour écrire dessous : le prénom passe à droite de la photo, sur deux colonnes */
  if(T<46&&n>3){rang=1;c=2;lig=Math.ceil(n/2);lc=lp/2;hl=hp/lig;T=Math.min(56,hl-3)}
  e.b=document.createElement('div');e.b.innerHTML=`<h3>${e.t}</h3>`+e.L.map((a,i)=>{const r=Math.floor(i/c),nb=r<lig-1?c:n-c*r,x=8+lp/2+lc*(i%c-(nb-1)/2),y=48+hl*r+(hl-(T+6+hn))/2;a.de=[10+x,yp+y+T/2,/pion ph/.test(PION(a.id,a.i||o.J[a.id].i))?T:T*.86];if(rang){const g=x-lc/2+8;a.de[0]=10+g+T/2;a.de[1]=yp+48+hl*(r+.5);return`<p class="fn g" style="left:${g+T+9}px;top:${48+hl*r}px;width:${lc-T-19}px;height:${hl}px"><span>${a.id}</span></p>`}return`<p class="fn" style="left:${x-lc/2}px;top:${y+T+6}px;width:${lc}px">${a.id}</p>`}).join('');fp.append(e.b);e.h=$('h3',e.b);e.n=$$('.fn',e.b);
  e.L.forEach((a,i)=>{const s=document.createElement('div');s.className='fj'+(o.J[a.id]&&o.J[a.id].g?' gb':'');s.innerHTML=PION(a.id,a.i||o.J[a.id].i);a.rond=!$('.pion',s).classList.contains('ph');s.style.setProperty('--p',BASE+'px');a.s=s;a.e=e;a.n=e.n[i];jou.push(a);
   if(e.ou==='ter'){const l=a.l=document.createElement('span'),c=$(`.jt[data-j="${a.id}"]`,ter),t=c&&$('.et',c),m=c&&$('.pion',c);l.className='fe';l.textContent=a.id;F.append(l);a.X=(a.x/100-.5)*LARG;a.Y=(.5-a.y/100)*LONG;
    if(t&&m){const u=rel(t,ter),k=rel(m,ter);a.page={dx:u.cx-k.cx,dy:u.y-k.cy,d:t.closest('.deux')?1:0,t:k.l};l.classList.toggle('deux',!!a.page.d)}else a.page={dx:0,dy:23,d:0,t:40}}
   if(a.rond)s.style.setProperty('--ini',(18/(a.page?a.page.t:38)).toFixed(3));
   F.append(s)})}
 mesure.remove();
 /* le haut du terrain d'abord : un joueur plus proche passe devant */
 jou.filter(a=>a.l).sort((a,b)=>b.Y-a.Y).forEach((a,i)=>{a.z=i});

 /* --- le minutage --- */
 const tA=calme?2.6:3.3,t0=tA+1.15,CAM=[];let t=tA+(calme?.1:3.7);
 for(const e of G){const n=e.L.length;e.a=t;e.L.forEach((a,j)=>a.t0=t+.16+.12*j);const lu=t+.16+.12*(n-1)+.45+.95+.26*n;if(e.ou==='coach'){e.z=lu+.5;t=e.z;continue}e.L.forEach((a,j)=>{a.t1=lu+(calme?0:.12*j);a.t2=a.t1+(calme?.5:.78)});e.z=lu+(calme?0:.12*(n-1))+(calme?.5:.78);t=e.z-(calme?0:.3)}
 const rang1=G[0].a,onze=G.filter(e=>e.ou==='ter'),fini=onze.length?onze[onze.length-1].z:tA;
 const fin=t+(o.coach?0:1.1),duree=fin+(calme?.5:1.05);

 /* --- la caméra : elle descend derrière notre but, remonte le terrain ligne après ligne, puis passe au-dessus --- */
 const plan=(t,x,y,th,d,s,cy)=>CAM.push({t,x,y,th:th*PI/180,p:d?1/d:0,s,cy}),milieu=u=>yb+(yp-yb)*u;
 const plein=u=>yb+(h-yb)*u;
 plan(tA-.1,0,4,75,118,w/73,plein(.54));plan(t0+.2,0,6,75,116,w/69,plein(.55));plan(rang1-.35,0,9,74,110,w/63,plein(.54));
 const TER=onze;TER.forEach((e,i)=>{const Y=e.L.map(a=>a.Y),X=e.L.map(a=>Math.abs(a.X)),m=(Math.min(...Y)+Math.max(...Y))/2,r=clamp((m+44)/80,0,1),ou=milieu(m<-34?.8:mi(.74,.62,r)),et=Math.max(0,Math.max(...Y)-Math.min(...Y)-8),s=Math.min(w/60,(w/2-46)/Math.max(14,Math.max(...X)))*(1-Math.min(.16,et*.008));
  const f=m-et*.1;plan(e.L[0].t1-.1,0,f-1,m<-34?64:mi(56,54,r),95,s*.98,ou);plan(e.z+.3,0,f+1,m<-34?63:mi(55,53,r),95,s*1.01,ou)});
 const tT=(TER.length?TER[TER.length-1].z+.3:tA)+1.25,cT=haut.y+rj.h*z0/2;plan(tT,0,0,0,0,sP*z0,cT);
 const T=CAM.map(k=>k.t),C6=['x','y','th','p','s','cy'].map(k=>[k,courbe(T,CAM.map(c=>c[k]))]);
 const camera=(t,b)=>{if(calme||t>=tT)return{x:0,y:0,th:0,p:0,s:sP*b.z,cx:b.x+(rt.x+rt.l/2)*b.z,cy:b.y+rj.h*b.z/2};const c={};for(const[k,f]of C6)c[k]=f(t);const e=doux(seg(t,CAM[CAM.length-2].t,tT));c.cx=mi(w/2,b.x+(rt.x+rt.l/2)*b.z,e);return c};
 const regard=(C,x,y,z=0)=>{const si=Math.sin(C.th),co=Math.cos(C.th),dy=y-C.y,k=1/(1+(dy*si-z*co)*C.p);return[C.cx+C.s*(x-C.x)*k,C.cy-C.s*(dy*co+z*si)*k,k]};
 /* un joueur a la taille de la page. Quand la caméra se penche, il est un peu plus petit : personne ne cache personne */
 const taille=(a,C,k,v)=>a.page.t*C.s*k/sP*mi(1,a.rond?.76:.86,Math.min(1,v*2));
 /* sous la caméra penchée, le prénom est posé sur le bas du maillot, comme à la télé. S'il touche un visage ou un autre prénom, il se décale au plus près */
 const PRE=-9;TER.forEach((e,i)=>{
  /* la caméra avance pendant qu'on lit : on regarde la place au début et à la fin */
  const VUES=[.05,.4,.75].map(d=>{const C=camera(e.z+d,haut);return{C,T:TER.slice(0,i+1).flatMap(q=>q.L).map(a=>{const p=regard(C,a.X,a.Y),K=taille(a,C,p[2],1);return{a,x:p[0],y:p[1]-K-2,l:K*(a.rond?1:.68)+3,h:K*(a.rond?.8:.64)}}),pl:[]}}),
   touche=(x,y,l,h,b)=>Math.max(0,Math.min((b.l+l)/2-Math.abs(b.x-x),Math.min(y+h,b.y+b.h)-Math.max(y,b.y)));
  e.L.map(a=>{a.lg=a.l.offsetWidth;return{a,l:a.lg+4,h:a.l.offsetHeight+2,p:VUES.map(V=>regard(V.C,a.X,a.Y))}}).sort((a,b)=>b.l-a.l).forEach(n=>{let m=1e9;const ou=(j,dx,dy)=>[clamp(n.p[j][0]+dx,n.l/2+2,w-n.l/2-2),n.p[j][1]+PRE+dy];
   for(let dy=-6;dy<=34;dy+=2)for(let k=0;k<=16;k++){const dx=(k%2?1:-1)*Math.ceil(k/2)*4;let c=Math.abs(dy)+Math.abs(dx)*.7;VUES.forEach((V,j)=>{const[x,y]=ou(j,dx,dy);for(const b of V.T)if(b.a!==n.a)c+=touche(x,y,n.l,n.h,b)*30;for(const b of V.pl)c+=touche(x,y,n.l,n.h,b)*45});if(c<m-.01){m=c;n.a.bas=dy;n.a.cote=dx}}
   VUES.forEach((V,j)=>{const[x,y]=ou(j,n.a.cote,n.a.bas);V.pl.push({x,y,l:n.l,h:n.h})})})});

 /* --- la fenêtre du match, sur la page : c'est elle qui grandit --- */
 const fw=$('.fw',st),r0=fw&&(()=>{const r=rel(fw,st);return r.y>30&&r.y+r.h<h?r:null})()||{x:10,y:52,l:w-20,h:0};
 const page=()=>{const r=rel(jeu,st),y=rel(ter,st).y;return{z:1,x:r.x,y}};

 const rogne=(n,a,b,c,d,r)=>n.style.clipPath=`inset(${a.toFixed(2)}px ${b.toFixed(2)}px ${c.toFixed(2)}px ${d.toFixed(2)}px round ${r.toFixed(1)}px)`;
 /* une lampe qui s'allume : deux hésitations, puis pleine lumière */
 const allume=t=>t<=0?0:t<.05?.75:t<.11?.12:t<.17?.9:t<.23?.35:Math.min(1,.75+(t-.23)*1.4);
 /* ce qui se passe dans le stade à l'instant t : d'abord la nuit et les téléphones, puis les projecteurs, le tifo, les drapeaux et les fumigènes */
 const etat=(t,C,v,ronds,ombres)=>{
  const L=[0,.2,.38,.54].map(d=>allume(t-t0-d)),jour=(L[0]+L[1]+L[2]+L[3])/4,R=[];let saut=.3,tir=t0+1.25,vise=null;
  for(const e of onze){saut=Math.max(saut,Math.sin(PI*seg(t,e.z-.5,e.z+1.3)));const f=e.L[0].t2-.1;if(t>f)tir=f;if(t>e.a&&t<=e.z+.3)vise=e}
  saut=Math.max(saut,Math.sin(PI*seg(t,t0+.3,rang1+.2)))*seg(t,t0,t0+.5);
  for(const m of ombres)R.push(m.x,m.y,m.r,m.a,0,0,0,0);for(const r of ronds)R.push(r.x,r.y,r.r,r.a,1,.045,0,0);
  /* les projecteurs balaient le terrain, puis se posent sur la ligne qu'on présente */
  const F=[],fo=(.42-.24*seg(t,rang1-.3,rang1+.6))*jour*Math.min(1,v*2);for(let i=0;i<6&&fo>.01;i++){const a=[-41,-14,14,41,-27,27][i],bx=30*Math.sin(t*.85+i*1.35),by=8+34*Math.cos(t*.6+i*2.1),k=vise?doux(seg(t,vise.a,vise.a+.9)):0,c=vise&&vise.L[i%vise.L.length],x=c?mi(bx,c.X,k):bx,y=c?mi(by,c.Y,k):by;F.push(a,87.8,40,x,y,0,fo);R.push(x,y,vise?mi(12,8.5,k):12,.26*fo+(vise?.05*k:0),2,0,0,0)}
  return{t,jour,plat:doux(seg(t,tT-.75,tT-.05)),lampes:L,tel:seg(t,tA,tA+.5)*Math.max(0,1-jour*1.6),feuille:1.1*seg(t,t0+.75,t0+1.7),baisse:1.1*seg(t,rang1+.6,rang1+1.7),toile:arrive(seg(t,t0+.65,t0+1.75))*(1-doux(seg(t,rang1+.5,rang1+1.5))),drap:seg(t,t0+.5,t0+1.5),fete:t0+1.55,feu:t0+1.35,fini:rang1-1.5,saut,ronds:R,faisceaux:F,tir:t<tir?1e3:tir,conf:t-fini+.15}};
 onze.forEach(e=>e.Y=e.L.reduce((s,a)=>s+a.Y,0)/e.L.length);
 /* le stade se prépare pendant que l'affiche est immobile : rien ne saccade. S'il est refusé, le terrain seul prend sa place */
 let gl=calme?0:null,g=null;const prepare=()=>{
  try{gl=PF.stade&&PF.stade.cree(cv,{w,h,c1:o.couleurs[0],c2:o.couleurs[1],ecu:o.ecu,tuile:96/sP,herbe:()=>motif})||0}catch(e){gl=0;const n=cv.cloneNode();cv.replaceWith(n);cv=n;if(window.console)console.warn(e.message)}};
 let cadree=0;
 function pose(t){
  /* 1. l'affiche : la fenêtre grandit, reste, puis se range en haut */
  const ev=calme?1:doux(seg(t,0,.5)),ra=calme?0:doux(seg(t,tA,tA+.72));
  if(!cadree&&t>=.5){cadree=1;o.cadre()}
  if(gl===null&&t>=1.8)prepare();if(gl===0&&!g)g=cv.getContext('2d');
  if(calme)fa1.style.opacity=1-seg(t,tA,tA+.4);
  else if(ra<=0)rogne(fa,mi(r0.y,0,ev),mi(w-r0.x-r0.l,0,ev),mi(h-r0.y-r0.h,0,ev),mi(r0.x,0,ev),mi(26,0,ev));
  else rogne(fa,mi(0,10,ra),mi(0,10,ra),mi(0,h-yb,ra),mi(0,10,ra),mi(0,26,ra));
  fa.style.opacity=calme?seg(t,0,.35):seg(t,0,.16);if(t<fin)fs.style.opacity=t<.5?(calme?seg(t,0,.35):0):1;if(t<fin)bt.style.opacity=seg(t,.35,.6);
  tete.style.opacity=calme?1:Math.max(1-seg(t,.3,.9),seg(t,tA,tA+.35));
  if(!calme&&t<tA+.8){const L=fa1.L||(fa1.L=[[$('.fc1',F),.3,0,26],[$('.fq .ecu',F),.42,0,0,1],[$$('.fq p',F)[1],.62,-40,0],[$('.fq .vs',F),.8,0,0],[$$('.fq p',F)[2],.74,40,0],[$('.fo2 div',F),.9,0,22,2]]);
   for(const[n,a,x,y,g]of L){const u=seg(t,a,a+.6),e=g===1?elan(u):arrive(u);if(g===2){[...n.children].forEach((c,i)=>{const v=arrive(seg(t,a+i*.07,a+.55+i*.07));c.style.opacity=v;c.style.transform=`translateY(${y*(1-v)}px)`});continue}n.style.opacity=Math.min(1,u*2.4);n.style.transform=g===1?`scale(${mi(.55,1,e)})`:`translate(${x*(1-e)}px,${y*(1-e)}px)`}
   const mo=1-seg(t,tA+.08,tA+.42);for(const n of bas){n.style.opacity=mo;n.style.transform=`translateY(${-90*ra}px)`}}
  fb.style.opacity=calme?seg(t,tA,tA+.4):seg(t,tA+.35,tA+.7);
  /* 2. à la fin, tout glisse jusqu'à la page */
  const s=calme?0:doux(seg(t,fin,fin+.85)),pg=t>=fin?page():null,b=s>0?{z:mi(haut.z,1,s),x:mi(haut.x,pg.x,s),y:mi(haut.y,pg.y,s)}:haut,C=camera(t,b),v=clamp(Math.sin(C.th)/.72,0,1);
  if(s>0){fa.style.transform=`translateY(${-(yb+10)*doux(seg(t,fin,fin+.5))}px)`;bt.style.opacity=1-seg(t,fin,fin+.2);bt.style.pointerEvents='none';fs.style.opacity=1-seg(t,fin+.3,fin+.85)}
  /* sur un petit téléphone, le bas du terrain passe sous les boutons de la page */
  if(s>0){const l=o.limite(),k=Math.max(0,h-l)*doux(seg(t,fin+.4,fin+.85));F.style.clipPath=pg.y+rj.h>l&&k>0?`inset(0 0 ${k.toFixed(1)}px 0)`:''}
  if(calme&&t>fin)F.style.opacity=1-seg(t,fin,duree);
  /* 3. le terrain. Vu d'au-dessus, il reprend la forme de celui de la page */
  const cache=t<(calme?.3:tA-.02);cv.style.visibility=cache?'hidden':'';
  if(!cache){const c=calme?1:doux(seg(t,tT-.62,tT-.06)),X0=mi(0,b.x+rt.x*b.z,c),Y0=mi(0,b.y,c),X1=mi(w,b.x+(rt.x+rt.l)*b.z,c),Y1=mi(h,b.y+rj.h*b.z,c),ronds=[],ombres=[];
   for(const a of jou)if(a.l){const u=calme?seg(t,a.t1,a.t2):seg(t,a.t2-.3,a.t2);if(u>0&&v>0)ombres.push({x:a.X,y:a.Y-.3,r:mi(7.5,4.6,u),a:.42*u*Math.min(1,v*2)});const r=seg(t,a.t2,a.t2+.55);if(!calme&&r>0&&r<1)ronds.push({x:a.X,y:a.Y,r:mi(3,9.5,arrive(r)),a:.85*(1-r)})}
   if(gl){cv.style.clipPath=c>0?`inset(${Y0}px ${w-X1}px ${h-Y1}px ${X0}px round ${26*c}px)`:'';gl.dessine(C,etat(t,C,v,ronds,ombres))}
   else{g.setTransform(dpr,0,0,dpr,0,0);g.clearRect(0,0,w,h);g.save();if(c>0){g.beginPath();g.roundRect(X0,Y0,X1-X0,Y1-Y0,26*c);g.clip()}scene(g,C,{v,w,h,z:b.z,c:coul,motif,ronds,ombres});g.restore()}}
  /* 4. la bulle du bas */
  const pe=calme?1:arrive(seg(t,G[0].a-.35,G[0].a+.15)),ps=doux(seg(t,fin,fin+.5));fp.style.transform=`translateY(${(Hp+20)*(1-pe+ps)}px)`;if(calme)fp.style.opacity=seg(t,tA,tA+.3);
  G.forEach((e,i)=>{const der=i===G.length-1,o=seg(t,e.a,e.a+.25)*(der?1:1-seg(t,e.z-.55,e.z-.32));e.b.style.visibility=o>0?'':'hidden';if(o<=0)return;e.h.style.opacity=o;e.h.style.transform=calme?'':`translateX(${26*(1-arrive(seg(t,e.a,e.a+.4)))}px)`});
  /* 5. chaque joueur : il arrive dans la bulle, puis rejoint sa place. Les remplaçants descendent s'asseoir : leur banc est sous le terrain, sur la page */
  for(const a of jou){
   const u=seg(t,a.t0,a.t0+.5),d=a.t1?seg(t,a.t1,a.t2):0,S=a.s.style,[x0,y0,T0]=a.de,lp=a.t1?1-seg(t,a.t1,a.t1+.18):1;a.n.style.opacity=Math.min(seg(t,a.t0+.1,a.t0+.4),lp);if(!calme)a.n.style.transform=`translateY(${10*(1-arrive(seg(t,a.t0+.1,a.t0+.5)))}px)`;
   if(t<a.t0){S.visibility='hidden';if(a.l)a.l.style.visibility='hidden';continue}
   let x=x0,y=y0+(calme?0:26*(1-arrive(u))),k=T0*(calme?1:mi(.62,1,elan(u))),op=Math.min(1,u*3),ky=1,kx=1,zi=7;
   if(a.e.ou==='coach'){y+=(Hp+20)*ps}
   else if(d>0){
    let X,Y,K;if(a.l){const p=regard(C,a.X,a.Y);K=taille(a,C,p[2],v);X=p[0];Y=p[1]-K/2*Math.min(1,v*1.25)}else{X=x0;Y=h+T0*.7;K=T0*.86}
    if(calme){if(d<.5){op*=1-d*2}else{x=X;y=Y;k=K;op*=d*2-1}}
    else{const e=doux(d),arcs=a.l?-(46+.14*Math.hypot(X-x0,Y-y0))*4*d*(1-d):-14*Math.sin(PI*Math.min(1,d*2.2));x=mi(x0,X,e);y=mi(y0,Y,e)+arcs;k=mi(T0,K,e);
     /* il se pose : un petit rebond, tout de suite calmé */
     const r=(t-a.t2)/.42;if(r>0&&r<1){const j=Math.sin(PI*r*2)*(1-r)*.13;ky=1-j;kx=1+j*.7;y+=K/2*j}}
    if(d>=1)zi=3}
   if(d>=1&&!a.l){S.visibility='hidden';continue}
   S.visibility='';S.zIndex=zi;S.opacity=op;S.transform=`translate(${x.toFixed(2)}px,${y.toFixed(2)}px) scale(${(k*kx/BASE).toFixed(4)},${(k*ky/BASE).toFixed(4)})`;
   if(a.l){const L=a.l.style,o=calme?seg(t,a.t1+.25,a.t2):Math.max(seg(t,a.t2-.08,a.t2+.2)*(a.e===TER[TER.length-1]?1:1-seg(t,a.e.z+.75,a.e.z+1.1)),seg(t,tT-.55,tT-.2));L.visibility=o>0?'':'hidden';if(o>0){const p=regard(C,a.X,a.Y),z=mi(b.z,1,v),X0=p[0]+mi(a.page.dx*b.z,0,v),X=v>0&&a.lg<w-8?mi(X0,clamp(X0+a.cote*v,a.lg/2+4,w-a.lg/2-4),Math.min(1,v*3)):X0,Y=p[1]+mi(a.page.dy*b.z,PRE+a.bas,v);L.opacity=o;L.transform=`translate(${X.toFixed(2)}px,${Y.toFixed(2)}px) translateX(-50%) scale(${z.toFixed(3)})`}}}
  }

 V={F,o,get stade(){return gl},t:0,raf:0,der:0,duree,fin,pose,moments:{affiche:1.9,lignes:G.map(e=>[e.t,e.a+.16+.12*(e.L.length-1)+.6,e.z]),dessus:tT+.2,fin}};const ici=V;
 pose(0);F.style.visibility='';document.documentElement.dataset.film=1;o.pages.classList.add('tourne');bt.onclick=()=>passe();if(o.temps!==undefined)return V;
 /* dans le noir, avant les projecteurs, on mesure : si le téléphone passe sous 38 images par seconde, le stade s'allège */
 const temps=[],juge=ms=>{if(!gl||ici.t<tA+.1||ici.t>rang1||gl.niveau>1)return;temps.push(ms);if(temps.length<12)return;const m=temps.sort((a,b)=>a-b)[6];temps.length=0;if(m>26){gl.allege();temps.length=0}else if(ici.t>t0+.8)gl.niveau=9};
 const tic=n=>{if(V!==ici||ici.pause)return;const dt=ici.der?Math.min(.05,(n-ici.der)/1000):0;if(ici.der)juge(n-ici.der);ici.der=n;ici.t+=dt;if(ici.t>=duree){fini();return}pose(ici.t);ici.raf=requestAnimationFrame(tic)};ici.tic=tic;ici.raf=requestAnimationFrame(tic);return V}

/* la page reprend la main : son terrain est exactement là où la vidéo s'est posée */
function fini(){
 const v=V;if(!v)return;V=null;cancelAnimationFrame(v.raf);v.o.pages.classList.remove('tourne');delete document.documentElement.dataset.film;v.F.style.pointerEvents='none';const lib=()=>{if(v.stade)v.stade.fin()};
 const a=PF.anime(v.F,[{opacity:getComputedStyle(v.F).opacity},{opacity:0}],{duration:180,easing:'linear'});if(a){a.onfinish=a.oncancel=()=>{v.F.remove();lib()}}else{v.F.remove();lib()}if(v.o.fini)v.o.fini()}
function passe(){if(!V)return;V.o.cadre();fini()}
function quitte(){const v=V;if(!v){$$('.film').forEach(n=>n.remove());return}V=null;cancelAnimationFrame(v.raf);v.o.pages.classList.remove('tourne');delete document.documentElement.dataset.film;v.F.remove();if(v.stade)v.stade.fin()}
addEventListener('keydown',e=>{if(e.key==='Escape'&&V)passe()});
PF.film={joue,passe,quitte,get la(){return V},
 /* pour les images : la vidéo arrêtée à un instant donné */
 arret(t){if(!V)return;V.pause=1;cancelAnimationFrame(V.raf);V.t=t;V.pose(t)}};
})();
