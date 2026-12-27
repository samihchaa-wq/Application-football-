/* Le dessin reste celui de joueur.src.js. Ces trajectoires sont exprimées
   dans le repère du bassin, en mètres pour un joueur de 1,50 m.
   Chaque événement garde sa propre horloge, même après le départ de la balle. */
const vuDe=(c,j,s)=>{const b=c.b,X=(b.x-j.x)/s,Z=(b.y-j.y)/.5/s,C=Math.cos(j.d),S=Math.sin(j.d);return[Z*C-X*S,(b.z+.14*c.Tj)/s,X*C+Z*S]};
/* Le pied suit le tibia dans le plan de flexion du genou. Même quand
   la jambe passe au-dessus du bassin, la pointe ne se retourne pas.
   Le repère vient des trois articulations, jamais d'un angle d'écran. */
function cheville(h,k,a,t,p,sol){
 const diff=(u,v)=>u.map((x,i)=>x-v[i]);
 const unit=v=>{const l=hyp(...v)||1;return v.map(x=>x/l)};
 const dot=(u,v)=>u[0]*v[0]+u[1]*v[1]+u[2]*v[2];
 const cross=(u,v)=>[u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]];
 const tibia=unit(diff(k,a)),axe=unit(cross(diff(h,k),tibia)),avant=cross(axe,tibia);
 const cible=unit(diff(p,t)),incl=clamp(Math.asin(clamp(dot(cible,tibia),-1,1)),-.73,.42);
 // Limiter la torsion autour du tibia. Pas de changement de branche à ±π.
 const lacet=clamp(Math.atan2(dot(cible,axe),Math.max(.38,dot(cible,avant))),-.50,.50);
 const dir=avant.map((x,i)=>Math.cos(incl)*(x*Math.cos(lacet)+axe[i]*Math.sin(lacet))+tibia[i]*Math.sin(incl));
 const hauteur=a[1]+sol,appui=1-smooth(.065,.14,hauteur);
 const fond=Math.max(-.018*appui,.052-hauteur-.119*dir[1],.058-hauteur+.029*dir[1]);
 for(let i=0;i<3;i++){
  const base=a[i]+(i===1?fond:0);
  t[i]=base-.029*dir[i];p[i]=base+.119*dir[i];
 }
}

function posture(c,j,o){
  if(j.role==='rond'||j.ge?.length)o.cheville=cheville;
  o.be=o.ga=o.te=o.tp=o.ro=o.acc=o.ep=o.eg=0;
  // Le pied reste au sol pendant la prise d'information. Le bassin
  // se décale sur un seul appui et l'épaule opposée s'ouvre.
  if(j.role==='rond'&&!j.sort){
    const phase=j.ph||0,t=c.t,libre=1-(o.run||0);
    const poids=Math.sin(t*1.83+phase+.62*Math.sin(t*.73+phase));
    const souffle=Math.sin(t*2.7+phase),appel=j.ouverture||0;
    const regard=clamp(o.hd||0,-.8,.8);
    o.veille={
      r:libre*(.031*poids+.024*regard),
      flex:libre*(.012*(1-poids*poids)+.041*appel),
      epaule:libre*(.16*regard-.063*poids),
      bras:libre*(.026*Math.sin(t*1.83+phase-.56)+.012*souffle),
      pret:libre*appel
    };
  }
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
    // L'appel est piloté par le pied d'appui, pas par le début de l'armé.
    const saut=G.saut||0,d=Math.sqrt(saut/9.1);
    const av=Math.max(G.av+.125,(G.saut?Math.sqrt(G.saut/6.25)+.38:0)),ret=velo?1.09:ciseau?.77:scorpion?.68:saut?.55:haut?.46:.50;
    const finTour=G.tour&&e.T?e.T:0;
    const k=smooth(e.apresTour?-.22:-av,saut?-d:-.028,q)*(1-smooth(finTour+.045,finTour+ret,f));
    if(!k&&!(G.tour&&e.T&&q<e.T&&q>=0))continue;
    const onde=(a,b,d,x=q)=>smooth(a,b,x)*(1-smooth(b,d,x));
    const arm=onde(-av,-.175,.012),frappe=smooth(-.17,.085,q);
    const effort=e.force??.65,axe=e.axe||0,angleSortie=e.ecart||0;
    const choc=e.choc??.7,allonge=(e.sortie||0)*.014;
    const retour=onde(0,.12,.43,f),direction=Math.sin(e.direction??angleSortie);
    const reponse=clamp((e.entree||0)/6);
    // Le premier appui absorbe l'arrivée. La jambe guide ensuite le
    // ballon dans le prolongement de la passe réellement partie.
    const frein=reponse*onde(-.144,.012,.215);
    const transfert=choc*retour;
    const amorti=onde(-.07,.062,.28),charge=onde(-av,-.11,.115);
    const relache=onde(-.05,.14,.45,f),balance=onde(-av,-.055,.46,f);
    const torsion=clamp(axe*.53+angleSortie*.32,-.72,.72);
    const accompagne=G.tient?0:1;
    const suite=onde(-.025,.095,.34,f),passe=e.renvoi?1:.56;
    const appui=G.tient?PF.appui(e,t):{h:0,cote:0};
    const rel=G.tient?smooth(-.075,.115,f):0;
    // La poussée se prolonge dans le vol. A la réception, le genou
    // fléchit avant que le bassin remonte, le bras amortit un peu plus tard.
    const vol=saut?Math.max(0,saut-9.1*q*q):0;
    const appel=saut?onde(-d-.21,-d-.073,-d+.018):0;
    const reception=saut?onde(d-.023,d+.078,d+.305):0;
    const sol=.108*appel+.132*reception;
    const air=saut?smooth(-d,-d+.125,q)*(1-smooth(d-.135,d,q)):0;
    const croisement=n==='hop'||n==='crossover',double=n==='doubleTour';
    const phase=finTour?clamp(q/finTour):0;
    const amplitude=Math.sin(PI*phase)**2;
    // Un tour simple garde son appui. Sur les variantes sautées le
    // décollage occupe seulement la partie centrale de l'orbite.
    const milieu=double?.5:.415,demi=double?.292:.30;
    const envol=(croisement||double)?Math.max(0,1-((phase-milieu)/demi)**2):0;
    const bond=envol*(double?.19:.137);
    o.y=Math.max(o.y,vol+bond);
    actif=Math.max(actif,k,amplitude);
    // Appui sous la hanche opposée. Les bras précèdent le pied et
    // se referment après le contact, à des hauteurs légèrement différentes.
    const poids=G.nuque||n==='front'||tete||n==='genoux'||n==='poitrine'?0:1;
    const avance=smooth(-.21,.15,q),bal=poids*(avance-.46);
    let be=.105*arm-.09*frappe,ga=-g*.115*poids,te=.10,tp=.19;
    let acc=.048*arm+.018*onde(.06,.17,.34,f)+sol;
    // Le bassin passe sur l'appui avant la frappe. L'épaule opposée
    // se libère ensuite. Une passe courte garde une amplitude réduite.
    const simple=!velo&&!ciseau&&!scorpion&&!haut&&!G.nuque&&!G.tient;
    if(simple){
      const piedFixe=poids*(1-air);
      aller('transfert',-g*.060*piedFixe*balance+.024*torsion*relache,k);
      aller('recul',-.043*charge+.027*relache*effort-.022*frein,k);
      aller('torsion',g*(.052*arm-.079*relache)*effort-.08*torsion*balance-.058*direction*retour,k);
      acc+=.037*amorti*(1-effort)-.024*relache*effort+.027*frein-.015*transfert;
      be+=.059*frein-.08*transfert;
      ga+=direction*.075*retour;
      ga+=.090*torsion*balance;
      if(!tete&&!revers){
        te=.16*charge-.095*relache;tp=.245*charge-.115*relache;
        aller('hd',clamp(torsion*.67,-.50,.50)*smooth(-.195,.078,q),k*.85);
      }
    }
    // La hanche initie le transfert. L'épaule puis le poignet
    // rattrapent le mouvement avec des retards distincts.
    const style=Math.sin((j.num||o.id||0)*2.4+e.tc*1.71);
    const delai=.028+.016*style;
    const prepare=onde(-av,-.135-delai,.078);
    const suit=onde(0,.15+delai,.45,f);
    const reprise=onde(.09,.245+delai,.49,f);
    const elan=.60+.32*effort+.08*style;
    if(simple&&!tete&&!revers){
      const ressort=poids*elan;
      acc+=.035*prepare-.018*suit+.032*reprise;
      be+=.081*prepare-.08*suit+.095*reprise;
      ga+=g*ressort*(-.065*prepare+.11*suit-.052*reprise);
      te+=.13*prepare+.145*suit-.07*reprise;
      tp+=.082*prepare+.123*suit-.05*reprise;
      o.torsion+=g*k*ressort*(.046*prepare-.075*suit+.031*reprise);
      o.transfert+=g*k*ressort*(-.023*prepare+.046*suit-.019*reprise);
      o.recul+=k*ressort*(-.024*prepare+.042*suit-.012*reprise);
    }
    if(simple&&!tete&&!revers){
      // La rotation part des hanches, la cage thoracique suit et le
      // coude freine après la main lors du retour en position neutre.
      const pousse=onde(-av,-.09,.12),libere=onde(-.09,.064,.30,f);
      const pivot=g*poids*elan;
      aller('bassin',pivot*(.174*pousse-.22*libere+.06*reprise),k);
      aller('clavicule',pivot*(-.035*prepare+.052*suit-.022*reprise),k);
      aller('coude',pivot*(.48*prepare-.62*suit+.29*reprise),k);
      aller('ro',-.31*ga,k);
    }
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
      const l=frappe-.84+.12*transfert-.42*reprise;
      be=-.095-.08*suite;
      pied(g,k,.123,.305+.235*l+.046*suite,.237+.108*l,-.73+.24*frappe,.12);
    }else if(revers){
      const lat=n==='pigeon',swing=smooth(-.215,.105,q);
      be=(scorpion?1.09:lat?.39:.35)*(.44+.56*swing);
      te=be*.85;tp=be*.65;ga=-g*(lat?.23:.105);
      const h=G.z-saut-.105+(swing-.748)*(scorpion?.74:.43)+.055*transfert;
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
      const h=G.z-saut-.078-.096*Math.sin(incl)+appui.h
        -(n==='volee'?.030:ciseau?.052:externe&&!bloque?.060:velo?.061:.006);
      const delta=frappe-smooth(-.17,.085,0);
      // Temps du genou, puis extension de la jambe. La vitesse n'est
      // pas nulle à l'impact. Pour un amorti le pied accompagne la chute.
      const bas=delta*(velo?.55:ciseau?.53:bloque?.13:(.145+.162*effort)*passe)+(.017+.044*effort)*suite+.042*transfert;
      const oriente=(.075*axe*delta+.082*Math.sin(angleSortie)*suite+
        .095*direction*retour)*accompagne;
      // D'abord le genou se referme, ensuite la pointe revient vers
      // le sol. La frappe suivante peut reprendre ce trajet en cours.
      const plie=(!bloque&&!croise&&!saut&&!G.tour)?onde(.05,.242,.47,f)*elan:0;
      const recul=.12*arm*(.64+.65*effort);
      const avant=delta*(croise?.07:velo?-.15:.24*passe)-recul+.055*effort*suite+allonge*retour;
      if(n==='aveugle')aller('hd',-g*.94,k);
      if(lateral){ga=-g*(ciseau?.86:.47);be=-.16;te=-.09;aller('ro',g*.23,k)}
      if(n==='pivot')o.d+=g*.54*(smooth(-.32,.22,q)-smooth(-.32,.22,0))*k;
      if(n==='volee')be=-.29;
      if(velo){
        // Ciseaux des jambes, descente sur le flanc, appui du bras,
        // retour accroupi puis debout. Le bassin descend avant le buste.
        const couche=smooth(-.295,.025,q),tombe=smooth(.012,.305,q);
        const releve=smooth(.355,.85,q),plie=smooth(.055,.48,q);
        be=-1.38*couche+.92*releve+.49*smooth(.56,.92,q);
        te=be*.74;tp=be*.53;ga=-g*.34*tombe;acc=.39*tombe-.21*releve+.114*appel;
        brasH=.76-.58*tombe+.31*releve;
        pied(g,k,r,lerp(h+bas,.058,plie),lerp(.29-.09*(frappe-.75)+.10*smooth(.06,.32,q),.39,plie),incl,angle);
      }else{
        if(ciseau){acc+=.123*onde(.115,.285,.58);ga*=1-smooth(.135,.52,q)}
        pied(g,k,r-(croise?.21:.045)*delta+g*oriente,Math.max(.052,h+bas-.14*plie),z+avant-.235*plie,incl-.53*plie,angle+g*torsion*.34*suite,
          interne?.53:externe?.38:croise?.07:lateral?.68:.14);
      }
    }
    if(saut){
      // La jambe libre ne se replie qu'après la dernière poussée.
      const replie=smooth(-d+.024,d-.044,q);
      const h=velo?lerp(.43,.07,replie):ciseau?lerp(.34,.078,replie):scorpion?.29:.135;
      const extension=velo?.25:ciseau?.225:scorpion?-.25:-.085;
      const pose=velo?smooth(-d,-d+.145,q)*(1-smooth(.47,.80,q)):air;
      pied(-g,pose,.137,h,extension,-.47);
      if(tete)pied(g,air,.13,.115,.045,-.54);
      if(!velo){
        be+=.15*appel+.19*reception;
        te+=.115*appel+.14*reception;
        ga-=g*.085*reception;
        brasH+=.09*air-.08*reception;
      }
    }
    if(G.tour&&e.T&&q>=0&&q<e.T){
      const p=q/e.T,autre=n==='hop'||n==='crossover',side=autre?-g:g;
      const a=TAU*G.tour*p-PI/2,r=autre?.192:.205;
      // Sur la portion haute, rapprocher la jambe de la hanche.
      const sommet=.5+.5*Math.sin(a),passage=Math.sin(PI*p);
      const w=smooth(0,autre?.34:.068,p)*(1-smooth(autre?.65:.932,1,p));
      // Centre de l'orbite sur le ballon en vol, dans le repère du joueur.
      pied(side,w,B[0]*side+Math.cos(a)*r,
        B[1]+Math.sin(a)*r-o.y-.015-.022*sommet,
        B[2]-.092+.052*passage-(autre?.035:.056)*sommet+(autre?.11*onde(.61,.84,1,p):0),.14*sommet-.19,.06,.22);
      if(!autre)pied(-g,amplitude,.126,.052+.065*envol,-g*.035,-.2);
      if(autre){
        const pose=smooth(0,.25,p)*(1-smooth(.78,1,p));
        pied(g,pose,n==='hop'?.15:.083,.052+.14*envol,n==='hop'?.028:.15,-.18);
      }
      ga+=side*(.14*Math.cos(a)-.11)*w;
      be-=.13*amplitude;acc+=.022*onde(.51,.68,.94,p);
      o.torsion=(o.torsion||0)+side*.09*Math.cos(a)*w;
      for(const b of [-1,1])vers(ma,b,w,{r:.435,h:.834+b*side*.054,f:.087});
    }
    aller('be',be,k);aller('ga',ga,k);aller('te',te,k);aller('tp',tp,k);aller('acc',acc,k);
    for(const b of [-1,1]){
      const cot=b*g;
      const inertie=onde(-av+.04,-.086+cot*.034+delai,.16);
      const fouette=onde(0,.126+delai+.032*cot,.435,f);
      const relance=onde(.135,.30+delai,.51,f);
      const balancier=elan*(inertie-.88*fouette+.37*relance);
      const oscillation=G.tient?Math.sin(7*q+cot*.54)*smooth(0,.18,q)*(1-smooth(0,.27,f)):0;
      // Pour les gestes couchés, la main accompagne sa propre épaule.
      if(ciseau||velo||scorpion||n==='pivot'){
        const incl=Math.sin(ga),droit=Math.cos(ga),ep=.37*droit-b*.17*incl;
        const h=.60-acc+ep*Math.cos(be),z=.02+(ep-.12)*Math.sin(be);
        vers(ma,b,k,{r:.17*droit+b*.37*incl+.19+.05*balancier,h:h-.16-.04*cot+.085*balancier,f:z+.12-.1*cot*bal+.124*cot*balancier});
        continue;
      }
      vers(ma,b,k,{r:largeur-cot*.038*poids+.045*balancier,h:brasH-cot*.083*poids+.077*cot*balancier-.06*relance+.042*cot*oscillation,
        f:.055-(.31+.14*effort)*cot*bal+.16*Math.sin(be)-.073*b*torsion*balance+.09*cot*balancier-.048*cot*oscillation});
    }
   }
   if(e.n==='main'){ /* il se baisse, prend le ballon, se relève, le lâche */
    const p=(t-e.t0)/e.d,k=smooth(.02,.34,p)*(1-smooth(.44,.76,p)),m=f<0?smooth(.04,.32,p):Math.exp(-11*f);
    aller('be',1.25,k);aller('acc',.28,k);aller('te',1.15,k);aller('tp',.35,k);
    for(const g of[-1,1]){const l=f<0?0:Math.min(1,f*9)*.12;vers(ma,g,m,{r:B[0]*g+.135+l,h:f<0?B[1]:.93,f:f<0?B[2]-.03:.27})}}
   else if(e.n==='leve'){ /* la semelle sur le ballon, il le ramène, glisse le pied dessous et le remonte */
    const p=(t-e.t0)/e.d,k=f<0?smooth(0,.20,p):Math.exp(-10*f),so=smooth(.62,.80,p),re=smooth(.86,1,p);
    vers(ja,e.g,k,{r:.10,h:lerp(lerp(.335,.045,so),.20,re),f:lerp(lerp(B[2]-.05,.02,so),.16,re),gr:.14,gh:.25,gf:1,pr:.01,ph:lerp(-.02,.0,so),pf:.12});aller('te',.18,k);aller('tp',.18,k)}}
  // Sur une remise derrière soi, laisser monter la balle devant
  // le visage, puis passer sous elle quand elle dépasse le front.
  for(const e of L)if(e.lob){
    const q=t-e.tc,esquive=smooth(-.23,.054,q)*(1-smooth(.20,.49,q));
    o.be-=.41*esquive;o.te-=.49*esquive;o.tp-=.24*esquive;
    o.recul=(o.recul||0)-.07*esquive;
    o.acc+=.059*esquive;
  }
  if(o.veille)for(const cle in o.veille)o.veille[cle]*=1-actif;
  if(actif){o.run*=1-actif;o.piv*=1-actif;o.leve*=1-actif;if(o.aw)o.aw=o.aw.map(x=>x*(1-actif))}
  if(ja[0].w||ja[1].w)o.jb=ja;if(ma[0].w||ma[1].w)o.ma=ma;
}
