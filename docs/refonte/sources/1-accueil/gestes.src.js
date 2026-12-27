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
  if(j.role==='rond'&&!j.sort&&j.pieds){
    const phase=j.ph||0,t=c.t,libre=1-(o.run||0);
    const poids=Math.sin(t*1.83+phase+.62*Math.sin(t*.73+phase));
    const souffle=Math.sin(t*2.7+phase),appel=j.ouverture||0;
    const regard=clamp(o.hd||0,-.8,.8);
    const p=o.pieds=j.pieds,charge=p?.charge||0,frein=p?.frein||0;
    const elan=p?.elan||0,bras=p?.bras||0;
    const signal=j.signal||0,ouvre=j.intention||0;
    o.be=.233*elan-.116*frein+.13*ouvre;
    o.ga=.72*charge-.067*regard;
    o.te=-.04*elan+.065*frein;
    o.ro=-o.ga*.52;
    // L'épaule accompagne le pied opposé. Sur un pas chassé,
    // le bassin tourne moins et reste prêt à pivoter vers la passe.
    o.bassin=(j.offre?.104:.178)*bras;
    o.clavicule=-.023*bras;
    o.coude=.28*bras-.17*signal;
    o.recul=-.053*frein;
    const reaction=j.reaction,depuis=t-(reaction?.t??t);
    const joie=reaction&&depuis>0&&depuis<.95?
      smooth(0,.224,depuis)*(1-smooth(.402,.95,depuis))*libre*(1-appel):0;
    o.be-=.135*joie;o.ga+=.107*joie*(reaction?.cote||0);
    o.veille={
      joie:joie*(reaction?.cote||0),deux:reaction?.grand?joie:0,
      r:libre*(.042*poids+.035*regard+charge),
      flex:libre*(.022*(1-poids*poids)+.027*appel+.042*ouvre+.077*frein+(p?.flex||0)),
      epaule:libre*(.25*regard-.083*poids-.26*bras),
      bras:libre*(.026*Math.sin(t*1.83+phase-.56)+.012*souffle),
      pret:libre*appel,course:bras,signal,ouvre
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
    // Si une passe est brève, partir de la pose courante au premier
    // instant disponible. Ne jamais commencer au milieu de l'armé.
    const debut=Math.max(e.apresTour?-.22:-av,(e.debut??(e.tc-av))-e.tc);
    const termine=finTour&&L.some(p=>p.apresTour&&Math.abs(p.tc-e.tc-finTour)<.02);
    const sortie=termine?smooth(finTour-.12,finTour+.055,f):smooth(finTour+.045,finTour+ret,f);
    const k=smooth(debut,saut?-d:-.028,q)*(1-sortie);
    if(!k&&!(G.tour&&e.T&&q<e.T&&q>=0))continue;
    const onde=(a,b,d,x=q)=>smooth(a,b,x)*(1-smooth(b,d,x));
    const arm=onde(-av,-.175,.012),frappe=smooth(-.17,.085,q);
    const effort=e.force??.65,axe=e.axe||0,angleSortie=e.ecart||0;
    const choc=e.choc??.7,allonge=(e.sortie||0)*.014;
    const retour=onde(0,.12,.43,f),direction=Math.sin(e.direction??angleSortie);
    const pente=clamp(((e.descente||2.8)-1.4)/4);
    const reponse=clamp(.65*(e.entree||0)/6+.35*pente);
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
    // Un contrôle accompagne la descente. Un renvoi prend de
    // l'amplitude derrière le genou puis accélère dans les derniers cm.
    const basDuCorps=['pied','droit','gauche','interieur','exterieur','pichenette','aveugle','volee'].includes(n);
    const tire=e.renvoi&&basDuCorps,controle=!e.renvoi&&basDuCorps;
    // Remise en cloche : moins de recul du talon, puis la pointe
    // accompagne la montée de la balle. Garder la hauteur au contact.
    // La durée de préparation dépend du partenaire. Une passe
    // voisine demande moins d'armé, un contrôle haut amortit plus.
    const profondeur=clamp((e.sortie||0)/6);
    const vitesse=tire?(.367+.497*effort+.077*style):.47+.151*pente;
    const arme=onde(-.42,-.19,-.018),detente=onde(-.127,.07,.29);
    const pendule=onde(-.33,-.105,.075)-.93*onde(-.087,.122,.41,f);
    const repriseAppui=onde(.128,.286,.477,f);
    if(basDuCorps){
      const energie=vitesse*poids;
      const absorbe=onde(-.086,.092+.024*style,.352,f);
      const rebond=onde(.066,.24+.028*style,.486,f);
      const plante=onde(-.284,-.113,.072);
      if(j.pieds){
        // Cheville et genou porteurs prennent d'abord la charge.
        // Le coude revient après le bassin, le regard reste stabilisé.
        const lateral=g*(.67+.33*style);
        const prend=.041*plante+(.036+.03*pente)*absorbe-.031*rebond;
        o.transfert-=k*lateral*prend;
        o.bassin+=k*g*.081*(plante-.62*rebond);
        o.torsion-=k*g*.122*(absorbe-.48*rebond);
        o.clavicule+=k*g*.027*(absorbe-rebond);
        acc+=.035*plante+.039*pente*absorbe-.022*rebond;
        brasH+=.062*plante-.03*absorbe+.034*rebond;
        largeur+=.036*absorbe;
      }
      if(j.pieds){
        // Flexion du genou porteur puis déroulé du pied. La tête
        // reste avec le ballon jusqu'à la fin de l'amorti.
        const releve=onde(-.13,.089,.314,f);
        const roule=k*(tire?.172+.237*effort:.066+.07*pente)*releve;
        if(roule>(o.roule||0)){o.roule=roule;o.porteur=-g}
        const sortie=tire?smooth(.012,.242,f):0;
        const suitBalle=clamp(-(j.lev||0),-.35,.4)*(1-.66*sortie);
        tp+=.59*suitBalle-.17*sortie;
        te+=.21*suitBalle-.102*sortie;
        if(n!=='aveugle')aller('hd',clamp((j.hd||0)*.78+.22*direction*sortie,-.93,.93),k*.84);
        // Le coude opposé prolonge le geste après la frappe.
        const rappel=onde(.03,.195,.46,f);
        o.coude=(o.coude||0)-g*k*.32*rappel;
        o.clavicule=(o.clavicule||0)+g*k*.023*rappel;
        o.recul+=k*(.031*releve-.029*rappel);
      }
      // Bassin en avance sur la ligne d'épaules, tête stabilisée.
      o.bassin+=k*g*energie*(.26*arme-.31*detente+.12*repriseAppui);
      o.torsion+=k*g*energie*.075*pendule;
      o.transfert+=k*g*energie*(-.06*arme-.04*detente+.053*repriseAppui);
      be+=energie*(.185*arme-.16*detente+.225*repriseAppui);
      ga-=g*energie*(.13*arme+.155*detente-.093*repriseAppui);
      acc+=energie*(.055*arme-.028*detente+.066*repriseAppui);
      te+=.17*arme-.07*detente;
      tp+=.23*arme-.183*detente;
      aller('ro',-.53*ga,k);
      largeur+=.062*arme+.07*detente;
      brasH+=.093*arme+.065*detente-.139*repriseAppui;
      if(controle){
        const amortit=onde(-.085,.067,.252);
        acc+=(.024+.046*pente)*amortit;be+=.108*amortit;tp+=.15*amortit;
      }
    }
    if(G.nuque){
      be=1.065+.04*rel;te=1.26+.04*rel;tp=.91-.29*rel;
      const plonge=onde(-.38,-.16,.01),redresse=onde(.014,.205,.44,f);
      acc=.045-appui.h+.111*plonge+.048*redresse;
      ga=g*appui.cote*.52-.38*g*rel;brasH=.70+.21*plonge-.11*redresse;largeur=.465;
      be+=.21*plonge-.38*redresse;te-=.39*redresse;
      aller('torsion',g*(.45*appui.cote-.124*rel),k);
      aller('hd',g*(appui.cote-.67*rel),k);
      aller('transfert',g*(.06*plonge-.096*rel),k);
    }else if(tete||n==='front'){
      const coup=smooth(-.14,.073,q);
      if(tete){
        be=-.155+.295*coup;te=-.23+.46*coup;tp=-.24+.32*coup;
        const fouet=onde(-.32,-.115,.005),suit=onde(0,.115,.39);
        be+=-.292*fouet+.377*suit;te+=-.175*fouet+.288*suit;
        tp+=-.21*fouet+.21*suit;
        // Déplier la jambe au moment où le front part vers la balle.
        // La nuque accompagne le coup sans bloquer la tête en haut.
        const pousse=onde(-.13,.008,.18);
        acc+=.067*fouet+.092*suit-.009*pousse;
        be+=.017*pousse;te+=.025*pousse;
        o.recul=(o.recul||0)+k*.006*pousse;
        aller('hoche',-.33+.67*coup,k);brasH+=.173*(1-coup)-.108*suit;
        largeur+=.094*fouet-.105*suit;
      }else{
        be=-.055-.14*rel;te=.12-.22*rel;tp=-.57+.41*rel;
        acc=.023-appui.h;largeur=.445;
      }
    }else if(n==='epaule'||n==='opposee'){
      const hausse=smooth(-.13,.052,q)*(1-smooth(.07,.24,q));
      const baisse=onde(-.33,-.14,.005),relance=onde(.002,.134,.42);
      ga=-g*(.035+.128*hausse-.18*baisse+.17*relance);te=.02;tp=.035;
      acc+=.112*baisse+.071*relance;
      aller('torsion',g*(.1*baisse-.086*relance),k);
      aller('transfert',-g*(.094*baisse-.078*relance),k);
      brasH+=.065*baisse+.115*relance;
      aller('ro',-g*.416,k);o.eg=g;aller('ep',hausse+.77*onde(-.141,0,.137),k);
      if(n==='opposee')aller('hd',-g*.69,k);
    }else if(n==='poitrine'){
      // Le sternum s'efface à la réception, les bras restent ouverts.
      const amorti=smooth(-.036,.143,q);
      const ouvre=onde(-.42,-.142,.022),repli=onde(.05,.203,.49,f);
      be=.065-.37*amorti-.22*ouvre+.41*repli;te=-.305+.43*repli;tp=.224+.131*repli;
      largeur=.47+.062*ouvre-.156*repli;brasH+=.253*ouvre+.099*amorti-.13*repli;
      aller('recul',.07*ouvre-.088*amorti+.08*repli+.022*onde(-.2,-.019,.094),k);
      acc+=.067*amorti;
    }else if(n==='genoux'){
      // Les chaussures restent au sol pendant la pince.
      acc=.131-appui.h;be=-.14;te=.02;tp=.24;
      for(const side of [-1,1])pied(side,k,.156,.052,.09,-.17,.23,.04);
    }else if(n==='cuisse'){
      const l=frappe-.84+.12*transfert-.42*reprise;
      be=-.095-.08*suite+.22*arme+.18*repriseAppui;
      ga-=g*(.16*arme+.111*suite);brasH+=.16*arme-.129*repriseAppui;
      tp+=.18*arme;acc+=.086*arme+.043*repriseAppui;
      pied(g,k,.123,.305+.235*l+.046*suite+.043*onde(-.192,0,.19),.237+.108*l,-.73+.24*frappe,.12);
    }else if(revers){
      const lat=n==='pigeon',swing=smooth(-.215,.105,q);
      const plonge=onde(-.307,-.084,.053),tombe=onde(.008,.188,.47);
      be=(scorpion?1.22:lat?.53:.54)*(.44+.56*swing)+.18*plonge+.28*tombe;
      te=be*.85;tp=be*.65;ga=-g*(lat?.23:.105);
      const h=G.z-saut-.105+(swing-.748)*(scorpion?.74:.43)+.055*transfert;
      pied(g,k,G.v,h,G.u+.10*(1-swing),-.42-1.36*swing,lat?.37:.06,.095);
      aller('hd',g*(.74*plonge+.41*tombe),k);
      aller('torsion',g*(.079*plonge-.094*tombe),k);
      aller('transfert',-g*(.092*plonge+.057*tombe),k);
      if(scorpion)brasH=.57;else{brasH+=.186*plonge-.073*tombe;largeur+=.077*plonge}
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
      // Dégager le tibia en ouvrant la hanche. Le ballon doit être
      // joué par le dessus du pied. La cheville ne compense pas le genou.
      const dessus=['pied','droit','gauche','aveugle','pichenette'].includes(n)||G.tour;
      const arrive=onde(-.194,-.006,.17);
      const delta=frappe-smooth(-.17,.085,0);
      // Temps du genou, puis extension de la jambe. La vitesse n'est
      // pas nulle à l'impact. Pour un amorti le pied accompagne la chute.
      let bas=delta*(velo?.55:ciseau?.53:bloque?.13:(.145+.162*effort)*passe)+(.017+.044*effort)*suite+.042*transfert;
      const oriente=(.075*axe*delta+.082*Math.sin(angleSortie)*suite+
        .095*direction*retour)*accompagne;
      // D'abord le genou se referme, ensuite la pointe revient vers
      // le sol. La frappe suivante peut reprendre ce trajet en cours.
      const plie=(!bloque&&!croise&&!saut&&!G.tour)?onde(.05,.242,.47,f)*elan:0;
      const recul=.12*arm*(.64+.65*effort);
      let avant=delta*(croise?.07:velo?-.15:.24*passe)-recul+.055*effort*suite+allonge*retour;
      if(basDuCorps){
        // Le talon décolle avant le coup de pied. Allonge complète
        // au renvoi, retrait du pied pour amortir une réception.
        const retourPied=onde(.095,.221,.414,f);
        if(tire){
          const bascule=onde(-.385,-.17,-.014);
          const extension=onde(.004,.092,.259,f);
          avant+=vitesse*(-.151*bascule+(.026+.062*profondeur)*extension+.048*retourPied);
          bas+=vitesse*(.07*bascule+.15*extension+.074*retourPied);
        }else{
          bas+=(.041+.071*pente)*onde(-.217,-.068,.002)-(.048+.044*pente)*onde(0,.063,.20);
          avant+=.054*onde(-.245,-.094,0)-.091*onde(0,.103,.293);
        }
      }
      if(n==='clipper'){
        // La jambe de frappe passe derrière le mollet d'appui.
        // Porter le bassin à l'opposé du ballon en gardant la semelle.
        const efface=onde(-.305,-.032,.246);
        o.transfert+=g*k*.060*efface;
        o.recul+=.031*k*efface;
        ga-=g*.122*efface;
        avant-=.023*efface;
      }
      if(n==='aveugle')aller('hd',-g*.94,k);
      if(lateral){ga=-g*(ciseau?.86:.47);be=-.16;te=-.09;aller('ro',g*.23,k)}
      if(n==='pivot')o.d+=g*.54*(smooth(-.32,.22,q)-smooth(-.32,.22,0))*k;
      if(n==='volee')be-=.25*onde(-.186,.035,.28);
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
        if(dessus){
          // Le talon reste en retrait de la verticale du ballon.
          // Recul du bassin dès la montée, pointe relevée au contact.
          o.recul-=k*.063*arrive;
          avant-=.029*arrive;
          bas-=(n==='pichenette'?.023:.007)*arrive;
        }
        if(n==='interieur'||n==='exterieur'){
          // Le genou s'écarte de la ligne du ballon sur les bords du pied.
          o.recul-=k*arrive*(interne?.109:.076);
          avant-=arrive*(interne?.031:.039);
          bas+=arrive*(interne?-.006:.008);
        }
        bas+=arrive*(ciseau?.037:n==='volee'?.016:0);
        pied(g,k,r-(croise?.21:.045)*delta+g*oriente,Math.max(.052,h+bas-.14*plie),z+avant-.235*plie,incl-.53*plie+(dessus?.196:n==='interieur'?.152:n==='exterieur'?.067:0)*arrive,angle+g*torsion*.34*suite,
          interne?.53:externe?.38:croise?.07:lateral?.68:dessus?.14+.36*arrive:.14);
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
    // Les acrobaties ont chacune une sortie distincte. Un retour
    // vertical après un retourné donnerait l'impression de flotter.
    if(velo){
      const repousse=onde(.325,.613,.936),appui=smooth(.08,.286,q)*(1-smooth(.56,.857,q));
      const pivote=smooth(.054,.348,q)*(1-smooth(.637,.93,q));
      const enroule=onde(.24,.57,.97);
      // Contact du flanc, regroupement des jambes, poussée sur une
      // main, une semelle revient sous le corps avant la seconde.
      ga-=g*.43*pivote;
      be+=.31*enroule+.49*repousse;
      te+=.43*enroule+.21*repousse;tp+=.36*enroule;
      acc+=.067*repousse;
      aller('transfert',-g*.115*pivote,k);
      aller('torsion',g*(.086*air-.114*appui+.093*repousse),k);
      aller('hd',g*.57*pivote,k);
      aller('ro',g*.33*pivote,k);
      const replie=smooth(.32,.566,q)*(1-smooth(.78,1.02,q));
      pied(-g,replie,.152,.058,-.115,-.20);
      pied(g,onde(.34,.605,.976),.196,.06,.215,-.16);
    }else if(ciseau||n==='pivot'){
      // La jambe opposée emmène la rotation et reprend la charge.
      const taille=ciseau?1:.63;
      const croise=onde(-.247,-.09,.071),reception=onde(.07,.31,.642);
      o.bassin=g*taille*k*(.37*croise-.42*reception);
      aller('torsion',g*taille*(.139*croise-.155*reception),k);
      aller('transfert',g*taille*(.071*croise-.089*reception),k);
      be+=taille*(.23*croise+.47*reception);
      te+=taille*(.16*croise+.38*reception);
      tp+=taille*.31*reception;
      ga-=g*taille*(.19*croise-.15*reception);
      // Ne pas ramener la cheville en ligne droite à travers la hanche.
      // Elle redescend d'abord devant le corps avant de se replier.
      const repli=smooth(.054,.423,q);
      if(ciseau)pied(g,onde(.044,.382,.708),.27,.082,.415-.535*repli,-.38);
      else pied(g,onde(.073,.29,.514),.27,.086,-.12,-.38);
    }else if(scorpion){
      // Plongeon en avant, la jambe de rappel est pliée en retard.
      // Les bras passent sous les épaules pour freiner la descente.
      const plonge=onde(-.25,-.006,.255),rappel=onde(.035,.232,.49);
      be+=.30*plonge;te+=.27*plonge;
      acc+=.138*rappel;
      aller('recul',.131*plonge+.17*rappel,k);
      pied(-g,air,.155,.245+.128*plonge,-.335,-.67);
      pied(g,onde(.088,.282,.6),.206,.11,-.22,-.54);
    }
    if(G.tour&&e.T&&q>=0&&q<e.T){
      const p=q/e.T,autre=n==='hop'||n==='crossover',side=autre?-g:g;
      const a=TAU*G.tour*p-PI/2,r=autre?.187:.205;
      // Sur la portion haute, rapprocher la jambe de la hanche.
      const sommet=.5+.5*Math.sin(a),passage=Math.sin(PI*p);
      // Lors du croisement, la jambe de rappel passe derrière la
      // trajectoire. Commencer à la retirer dès que la pointe a franchi
      // le sommet, sans attendre la descente complète du ballon.
      const w=smooth(0,autre?.399:.106,p)*(1-smooth(autre?.568:.888,1,p));
      // Centre de l'orbite sur le ballon en vol, dans le repère du joueur.
      const repli=autre?smooth(.61,.952,p):0;
      pied(side,w,B[0]*side+Math.cos(a)*r+.135*repli,
        B[1]+Math.sin(a)*r-o.y-.015-.022*sommet-.105*repli,
        B[2]-.092+.052*passage-(autre?.035:.056)*sommet+(autre?.11*onde(.61,.84,1,p):0),.14*sommet-.19,.06,.22);
      if(!autre)pied(-g,amplitude,.126,.052+.065*envol,-g*.035,-.2);
      if(autre){
        const pose=smooth(0,.25,p)*(1-smooth(.78,1,p));
        pied(g,pose,n==='hop'?.15:.083,.052+.14*envol,n==='hop'?.028:.15,-.18);
      }
      ga+=side*(.14*Math.cos(a)-.11)*w;
      be-=.13*amplitude;acc+=.022*onde(.51,.68,.94,p);
      o.torsion=(o.torsion||0)+side*.09*Math.cos(a)*w;
      for(const b of [-1,1]){
        const oppose=b*side;
        const arc=Math.sin(TAU*p-.62);
        vers(ma,b,w,{r:.441+.048*sommet,h:.81+oppose*(.055+.112*arc),
          f:.091-.129*oppose*Math.cos(a*.5)});
      }
    }
    aller('be',be,k);aller('ga',ga,k);aller('te',te,k);aller('tp',tp,k);aller('acc',acc,k);
    for(const b of [-1,1]){
      const cot=b*g;
      const inertie=onde(-av+.04,-.086+cot*.034+delai,.16);
      const fouette=onde(0,.126+delai+.032*cot,.435,f);
      const relance=onde(.135,.30+delai,.51,f);
      const balancier=elan*(inertie-.88*fouette+.37*relance);
      const contre=basDuCorps?vitesse*cot*pendule:0;
      const oscillation=G.tient?Math.sin(7*q+cot*.54)*smooth(0,.18,q)*(1-smooth(0,.27,f)):0;
      // Pour les gestes couchés, la main accompagne sa propre épaule.
      if(velo){
        const air=onde(-.274,-.018,.199),pousse=onde(.047,.354,.82);
        const appui=cot<0?smooth(.045,.274,q)*(1-smooth(.458,.754,q)):0;
        const lance=onde(.248,.546,.883);
        const r=.29+.174*air+.226*appui+.086*lance;
        const h=.77-acc+.148*air-.281*appui+.097*cot*lance;
        const z=.018-.17*air-.035*appui+.24*lance+.117*cot*balancier;
        vers(ma,b,k,{r,h,f:z});
        continue;
      }
      if(scorpion){
        const plonge=onde(-.37,-.10,.236),freine=onde(.02,.224,.515);
        vers(ma,b,k,{r:.31+.088*plonge-.082*freine,
          h:.71-acc-.24*plonge-.205*freine+.06*cot*balancier,
          f:.14+.403*plonge+.48*freine-.082*cot*balancier});
        continue;
      }
      if(ciseau||n==='pivot'){
        const incl=Math.sin(ga),droit=Math.cos(ga),ep=.37*droit-b*.17*incl;
        const h=.60-acc+ep*Math.cos(be),z=.02+(ep-.12)*Math.sin(be);
        vers(ma,b,k,{r:.17*droit+b*.37*incl+.19+.05*balancier,h:h-.16-.04*cot+.085*balancier,f:z+.12-.1*cot*bal+.124*cot*balancier});
        continue;
      }
      if((n==='foulard'||n==='clipper')&&cot<0){
        // Sur le pied croisé, projeter le bras d'équilibre vers
        // l'avant pour dégager le flanc et ouvrir le passage au ballon.
        const ouvre=onde(-.53,-.115,.368),ramene=onde(-.101,.103,.38);
        vers(ma,b,k,{r:.288+.044*ouvre-.098*ramene,h:.784+.226*ouvre+.132*ramene,
          f:.105+.336*ouvre-.375*ramene});
        continue;
      }
      // Dégager l'avant-bras du chemin de la balle. Le coude
      // s'ouvre avant le contrôle puis la main redescend en retard.
      const passage=j.pieds&&e.recoit&&(basDuCorps||n==='cuisse'||n==='poitrine')?
        onde(-.38,-.073,.245)*smooth(-.06,.22,B[0]*b):0;
      vers(ma,b,k,{r:largeur+.078*passage-cot*.038*poids+.045*balancier-.078*contre,h:brasH-.124*passage-.133*contre-cot*.083*poids+.077*cot*balancier-.06*relance+.042*cot*oscillation,
        f:.055-.162*passage+.185*contre-(.31+.14*effort)*cot*bal+.16*Math.sin(be)-.073*b*torsion*balance+.09*cot*balancier-.048*cot*oscillation});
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
