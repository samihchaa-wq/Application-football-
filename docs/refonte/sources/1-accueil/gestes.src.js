/* Le dessin reste celui de joueur.src.js. Ces trajectoires sont exprimées
   dans le repère du bassin, en mètres pour un joueur de 1,50 m.
   Chaque événement garde sa propre horloge, même après le départ de la balle. */
const vuDe=(c,j,s)=>{const b=c.b,X=(b.x-j.x)/s,Z=(b.y-j.y)/.5/s,C=Math.cos(j.d),S=Math.sin(j.d);return[Z*C-X*S,(b.z+.14*c.Tj)/s,X*C+Z*S]};
function posture(c,j,o){
  o.be=o.ga=o.te=o.tp=o.ro=o.acc=o.ep=o.eg=0;
  const L=j.ge;if(!L||!L.length)return;
  const t=c.t,B=vuDe(c,j,o.s),ja=[{w:0},{w:0}],ma=[{w:0},{w:0}];
  const aller=(k,x,w)=>o[k]=lerp(o[k]||0,x,w);
  const vers=(T,g,w,q)=>{
    const J=T[g>0?1:0];if(w<=0)return;
    if(!J.w)Object.assign(J,q,{w});
    else{
      // Mélange continu, y compris si le même pied doit rejouer.
      const total=w+J.w*(1-w);
      for(const k in q)J[k]=lerp(J[k],q[k],w/total);
      J.w=total;
    }
  };
  let actif=0;
  for(const e of L){
   const q=t-e.tc,f=t-e.tf,n=e.n,g=e.g,G=PF.touches[n];
   if(G){
    const velo=n==='bicyclette',scorpion=n==='scorpion',ciseau=n==='ciseau';
    const lateral=ciseau||n==='pivot',revers=n==='talon'||n==='talonSaute'||n==='pigeon'||scorpion;
    const haut=G.nuque||n==='front',tete=n==='tete'||n==='teteSautee';
    const av=Math.max(G.av+.075,(G.saut?Math.sqrt(G.saut/6.25)+.38:0)),ret=velo?1.26:ciseau?.86:scorpion?.69:G.saut?.52:haut?.37:.36;
    const finTour=G.tour&&e.T?e.T:0;
    const k=smooth(e.apresTour?-.115:-av,G.saut?-Math.sqrt(G.saut/6.25):-.028,q)*(1-smooth(finTour+.045,finTour+ret,f));
    if(!k&&!(G.tour&&e.T&&q<e.T&&q>=0))continue;
    const onde=(a,b,d,x=q)=>smooth(a,b,x)*(1-smooth(b,d,x));
    const arm=onde(-av,-.16,.01),frappe=smooth(-.17,.085,q);
    const suite=onde(-.025,.095,.34,f),passe=e.renvoi?1:.56;
    const appui=G.tient?PF.appui(e,t):{h:0,cote:0};
    const rel=G.tient?smooth(-.075,.115,f):0;
    const saut=G.saut||0,d=Math.sqrt(2*saut/12.5);
    // Appel et réception, indépendants du nombre d'images par seconde.
    const vol=saut?Math.max(0,saut-6.25*q*q):0;
    const sol=saut?.115*(onde(-d-.22,-d-.09,-d)+onde(d,d+.095,d+.32)):0;
    const air=saut?smooth(-d-.18,-d,q)*(1-smooth(d,d+.18,q)):0;
    const amplitude=G.tour&&e.T?Math.sin(PI*clamp(q/e.T))**2:0;
    const bond=amplitude*(n==='doubleTour'?.29:n==='hop'||n==='crossover'?.165:.085);
    o.y=Math.max(o.y,vol+bond);
    actif=Math.max(actif,k,amplitude);
    // Appui sous la hanche opposée. Les bras précèdent le pied et
    // se referment après le contact, à des hauteurs légèrement différentes.
    const poids=G.nuque||n==='front'||tete||n==='genoux'||n==='poitrine'?0:1;
    const avance=smooth(-.21,.15,q),bal=poids*(avance-.46);
    let be=.105*arm-.09*frappe,ga=-g*.115*poids,te=.10,tp=.19;
    let acc=.058*arm+.024*onde(.06,.17,.34,f)+sol;
    let largeur=.38+.063*arm+.04*frappe,brasH=.79+.095*arm-.045*suite;
    const pied=(side,w,r,h,z,incl=0,angle=.06,ouverture=.16)=>{
      // Pôle du genou perpendiculaire au tibia visé dans le plan
      // sagittal. Il reste devant, y compris sur une flexion arrière.
      const dz=z+.12*Math.sin(be),dy=.57-acc-h;
      const den=Math.max(.12,hyp(dz,dy)),long=.124*Math.cos(incl);
      vers(ja,side,w,{r,h,f:z,gr:ouverture,gh:dz/den,gf:dy/den,
        pr:long*Math.sin(angle),ph:.124*Math.sin(incl),pf:long*Math.cos(angle)});
    };
    if(G.nuque){
      be=1.065+.04*rel;te=1.26+.04*rel;tp=.91-.29*rel;
      acc=.045-appui.h;ga=g*appui.cote*.52-.31*g*rel;brasH=.70;largeur=.43;
    }else if(tete||n==='front'){
      const coup=smooth(-.14,.073,q);
      if(tete){
        be=-.155+.295*coup;te=-.23+.46*coup;tp=-.24+.32*coup;
        aller('hoche',-.33+.67*coup,k);brasH+=.09*(1-coup);
      }else{
        be=-.055-.14*rel;te=.12-.22*rel;tp=-.57+.41*rel;
        acc=.023-appui.h;largeur=.445;
      }
    }else if(n==='epaule'||n==='opposee'){
      const hausse=smooth(-.13,.052,q)*(1-smooth(.07,.24,q));
      ga=-g*(.035+.128*hausse);te=.02;tp=.035;
      aller('ro',-g*.29,k);o.eg=g;aller('ep',hausse,k);
      if(n==='opposee')aller('hd',-g*.69,k);
    }else if(n==='poitrine'){
      // Le sternum s'efface à la réception, les bras restent ouverts.
      const amorti=smooth(-.07,.135,q);
      be=.065-.30*amorti;te=-.17;tp=.15;largeur=.47;
      acc+=.067*amorti;
    }else if(n==='genoux'){
      // Les chaussures restent au sol pendant la pince.
      acc=.131-appui.h;be=-.14;te=.02;tp=.24;
      for(const side of [-1,1])pied(side,k,.156,.052,.09,-.17,.23,.04);
    }else if(n==='cuisse'){
      const l=frappe-.84;
      be=-.095-.08*suite;
      pied(g,k,.123,.305+.235*l+.046*suite,.237+.108*l,-.73+.24*frappe,.12);
    }else if(revers){
      const lat=n==='pigeon',swing=smooth(-.215,.105,q);
      be=(scorpion?1.09:lat?.39:.35)*(.44+.56*swing);
      te=be*.85;tp=be*.65;ga=-g*(lat?.23:.105);
      const h=G.z-saut-.105+(swing-.748)*(scorpion?.74:.43);
      pied(g,k,G.v,h,G.u+.10*(1-swing),-.42-1.36*swing,lat?.37:.06,.095);
      if(scorpion)brasH=.57;
    }else{
      const interne=n==='interieur'||n==='poseInterne',externe=n==='exterieur'||n==='poseExterne';
      const croise=n==='croise'||n==='clipper'||n==='foulard';
      const angle=interne?1.04:externe?-.61:croise?-.91:lateral?.47:.05;
      const pique=n==='pichenette',bloque=!!G.tient;
      const incl=bloque?.21+.16*rel:pique?-.24+.82*frappe:-.48+.55*frappe+.16*suite;
      const r=G.v-.096*Math.sin(angle);
      const z=G.u-.096*Math.cos(angle)*Math.cos(incl);
      const h=G.z-saut-.078-.096*Math.sin(incl)+appui.h;
      const delta=frappe-smooth(-.17,.085,0);
      // Temps du genou, puis extension de la jambe. La vitesse n'est
      // pas nulle à l'impact. Pour un amorti le pied accompagne la chute.
      const bas=delta*(velo?.55:ciseau?.53:bloque?.13:.24*passe)+.028*suite;
      const avant=delta*(croise?.07:velo?-.15:.24*passe)-.08*arm;
      if(n==='aveugle')aller('hd',-g*.94,k);
      if(lateral){ga=-g*(ciseau?.86:.47);be=-.16;te=-.09;aller('ro',g*.23,k)}
      if(n==='pivot')o.d+=g*.54*(smooth(-.32,.22,q)-smooth(-.32,.22,0))*k;
      if(n==='volee')be=-.29;
      if(velo){
        // Ciseaux des jambes, descente sur le flanc, appui du bras,
        // retour accroupi puis debout. Le bassin descend avant le buste.
        const couche=smooth(-.39,.025,q),tombe=smooth(.04,.40,q);
        const releve=smooth(.48,.99,q),plie=smooth(.18,.50,q);
        be=-1.38*couche+.92*releve+.49*smooth(.67,1.04,q);
        te=be*.74;tp=be*.53;ga=-g*.34*tombe;acc=.39*tombe-.21*releve;
        brasH=.76-.58*tombe+.31*releve;
        pied(g,k,r,lerp(h+bas,.058,plie),lerp(z+avant,.31,plie),incl,angle);
      }else{
        if(ciseau){acc+=.215*onde(.18,.36,.78);ga*=1-smooth(.34,.74,q)}
        pied(g,k,r-(croise?.21:.045)*delta,Math.max(.052,h+bas),z+avant,incl,angle,
          interne?.53:externe?.38:croise?.07:lateral?.68:.14);
      }
    }
    if(saut){
      const replie=velo||ciseau?smooth(-.19,.13,q):0;
      const w=velo?k:air;
      const h=velo?lerp(.54,.075,replie):ciseau?lerp(.39,.09,replie):scorpion?.36:.145;
      pied(-g,w,.137,h,scorpion?-.27:velo?.36:ciseau?.26:-.085,-.47);
      if(tete)pied(g,air,.13,.115,.045,-.54);
    }
    if(n==='hop'||n==='crossover'){
      const leve=smooth(-.21,.055,q)*(1-smooth(finTour-.04,finTour+.19,q));
      pied(-g,leve,.075,.32,.172,-.42);
    }
    if(G.tour&&e.T&&q>=0&&q<e.T){
      const p=q/e.T,autre=n==='hop'||n==='crossover',side=autre?-g:g;
      const a=TAU*G.tour*p-PI/2,r=.194;
      const w=smooth(0,autre?.24:.19,p)*(1-smooth(autre?.71:.78,1,p));
      // Centre de l'orbite sur le ballon en vol, dans le repère du joueur.
      pied(side,w,B[0]*side+Math.cos(a)*r,B[1]+Math.sin(a)*r-o.y-.02,
        B[2]-.10,-.13,.015,.42);
      if(!autre)pied(-g,smooth(0,.085,p)*(1-smooth(.915,1,p)),.126,.052+.1*amplitude,-g*.035,-.2);
      if(autre)pied(g,w,n==='hop'?.17:.025,.25,n==='hop'?-.13:.31,-.28);
      aller('ga',-side*.185,w);aller('be',-.14,w);
      for(const b of [-1,1])vers(ma,b,w,{r:.435,h:.834+b*side*.054,f:.087});
    }
    aller('be',be,k);aller('ga',ga,k);aller('te',te,k);aller('tp',tp,k);aller('acc',acc,k);
    for(const b of [-1,1]){
      const cot=b*g;
      // Pour les gestes couchés, la main accompagne sa propre épaule.
      if(ciseau||velo||scorpion||n==='pivot'){
        const incl=Math.sin(ga),droit=Math.cos(ga),ep=.37*droit-b*.17*incl;
        const h=.60-acc+ep*Math.cos(be),z=.02+(ep-.12)*Math.sin(be);
        vers(ma,b,k,{r:.17*droit+b*.37*incl+.19,h:h-.16-.04*cot,f:z+.12-.1*cot*bal});
        continue;
      }
      vers(ma,b,k,{r:largeur-cot*.038*poids,h:brasH-cot*.083*poids,
        f:.055-.30*cot*bal+.16*Math.sin(be)});
    }
   }
   if(e.n==='main'){ /* il se baisse, prend le ballon, se relève, le lâche */
    const p=(t-e.t0)/e.d,k=smooth(.02,.34,p)*(1-smooth(.44,.76,p)),m=f<0?smooth(.04,.32,p):Math.exp(-11*f);
    aller('be',1.25,k);aller('acc',.28,k);aller('te',1.15,k);aller('tp',.35,k);
    for(const g of[-1,1]){const l=f<0?0:Math.min(1,f*9)*.12;vers(ma,g,m,{r:B[0]*g+.135+l,h:f<0?B[1]:.93,f:f<0?B[2]-.03:.27})}}
   else if(e.n==='leve'){ /* la semelle sur le ballon, il le ramène, glisse le pied dessous et le remonte */
    const p=(t-e.t0)/e.d,k=f<0?smooth(0,.20,p):Math.exp(-10*f),so=smooth(.62,.80,p),re=smooth(.86,1,p);
    vers(ja,e.g,k,{r:.10,h:lerp(lerp(.335,.045,so),.20,re),f:lerp(lerp(B[2]-.05,.02,so),.16,re),gr:.14,gh:.25,gf:1,pr:.01,ph:lerp(-.02,.0,so),pf:.12});aller('te',.18,k);aller('tp',.18,k)}}
  if(actif){o.run*=1-actif;o.piv*=1-actif;o.leve*=1-actif;if(o.aw)o.aw=o.aw.map(x=>x*(1-actif))}
  if(ja[0].w||ja[1].w)o.jb=ja;if(ma[0].w||ma[1].w)o.ma=ma;
}
