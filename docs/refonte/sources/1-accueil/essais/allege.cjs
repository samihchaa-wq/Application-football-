// Quand l'appareil peine, les joueurs gardent leur forme avec bien moins de
// facettes, sans trou. Le dessin normal, lui, ne change pas.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const PF={lerp:(x,y,t)=>x+(y-x)*t,clamp:(x,a=0,b=1)=>Math.max(a,Math.min(x,b)),Spring:class{},rejouer(){},
 smooth(a,b,x){const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)}};
const window={};
new Function('window',lire('../../valides/1-accueil.html').split('/* three.min.js */')[1].split('</script>')[0])(window);
const rien=()=>new Proxy(function(){},{get:(o,k)=>k===Symbol.toPrimitive?()=>0:rien(),apply:()=>rien(),construct:()=>rien(),set:()=>true});
window.TROIS={...window.TROIS,WebGLRenderer:class{constructor(o){this.domElement=o.canvas;this.debug={};this.capabilities=rien();this.shadowMap={}}
 setPixelRatio(q){this.q=q}getPixelRatio(){return this.q}setSize(){}setClearColor(){}render(){}compile(){}initTexture(){}setRenderTarget(){}getContext(){return rien()}}};
new Function('PF',lire('terrain.js'))(PF);
const x=new Proxy({createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),getImageData:(a,b,w,h)=>({data:new Uint8ClampedArray(w*h*4)}),measureText:()=>({width:10})},
 {get:(o,k)=>k in o?o[k]:()=>rien(),set:(o,k,v)=>(o[k]=v,true)});
const document={createElement:()=>({style:{},setAttribute(){},addEventListener(){},getContext:()=>x})};
const alertes=[];
new Function('window','PF','document','devicePixelRatio','console',lire('scene3d.js'))(window,PF,document,2,{warn:(...m)=>alertes.push(m.join(' '))});
const c=PF.terrain,ressort=v=>({x:v,t:v});
Object.assign(c,{W:400,H:400,t:5,Tj:1,gB:1.12,mode:'cercle',txt:{a:'',ha:''},places:[],V:{pxm:ressort(130),ya:ressort(0),cy:ressort(300),x:ressort(0),z:ressort(0)}});
PF.trois.monter(c);
assert(!PF.trois.secours,'le vrai dessin doit démarrer : '+alertes.join(' | '));
const facettes=q=>q.M.geometry.index.count/3,R=PF.trois.R;
// Une pièce est fermée si chaque côté de facette sert à deux facettes.
// Aux deux bouts, plusieurs points sont au même endroit : on compare les places.
const fermee=(q,nom)=>{const cotes=new Map(),g=q.M.geometry,p=g.attributes.position,h=g.attributes.aH;
 const i=Array.from(g.index.array,n=>[p.getX(n),p.getY(n),p.getZ(n)].map(v=>(v+0).toFixed(5).replace('-0.00000','0.00000')).join()+'/'+h.getX(n));
 for(let k=0;k<i.length;k+=3)for(const[a,b]of[[i[k],i[k+1]],[i[k+1],i[k+2]],[i[k+2],i[k]]]){const s=a<b?a+'|'+b:b+'|'+a;cotes.set(s,(cotes.get(s)||0)+1)}
 assert([...cotes.values()].every(n=>n===2),nom+' : la pièce a un trou')};
PF.trois.finesse(0,c);const plein=[facettes(R.G),facettes(R.H)];
assert.deepEqual(plein,[192,616],'le dessin normal ne change pas');
fermee(R.G,'corps');fermee(R.H,'tête');
PF.trois.finesse(3,c);
assert(facettes(R.G)*2.9<plein[0],'corps allégé');assert(facettes(R.H)*2.9<plein[1],'tête allégée');
assert.equal(R.G.B.geometry,R.G.M.geometry,'le contour suit la même forme');
fermee(R.G,'corps allégé');fermee(R.H,'tête allégée');
PF.trois.finesse(0,c);assert.deepEqual([facettes(R.G),facettes(R.H)],plein,'le dessin plein revient');
console.log('ok');
