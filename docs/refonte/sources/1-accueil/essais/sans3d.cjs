// Sur un appareil sans 3D, le joueur garde le dessin simple de la maquette :
// les cheveux en haut de la tête, le visage dessous, rien que des cheveux vu de
// dos. On rejoue les traits du canevas pour lire la couleur visible à un point.
const assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const lire=f=>fs.readFileSync(path.join(__dirname,'..',f),'utf8');
const PF={lerp:(x,y,t)=>x+(y-x)*t,clamp:(x,a=0,b=1)=>Math.max(a,Math.min(x,b)),Spring:class{},rejouer(){},
 smooth(a,b,x){const t=PF.clamp((x-a)/(b-a));return t*t*(3-2*t)}};
const window={},poses=[];
new Function('window',lire('../../valides/1-accueil.html').split('/* three.min.js */')[1].split('</script>')[0])(window);
new Function('PF',lire('terrain.js'))(PF);
let trace=[];
const x=new Proxy({beginPath(){trace=[]},setTransform(){poses.length=0},
 moveTo(a,b){trace.push([a,b])},lineTo(a,b){trace.push([a,b])},
 arc(a,b,r,d=0,f=Math.PI*2){trace.push({a,b,r,d,f})},
 stroke(){poses.push({points:trace.slice(),l:this.lineWidth/2,c:this.strokeStyle})},
 fill(){poses.push({ronds:trace.slice(),c:this.fillStyle})}},
 {get:(o,k)=>k in o?o[k]:()=>{},set:(o,k,v)=>(o[k]=v,true)});
const document={createElement:()=>({setAttribute(){},addEventListener(){},getContext:t=>t==='2d'?x:null})};
new Function('window','PF','document','devicePixelRatio','console',lire('scene3d.js'))(window,PF,document,1,{warn(){}});
const c=PF.terrain,J=130,ressort=x=>({x,t:x});
Object.assign(c,{W:400,H:400,t:5,Tj:1,gB:1.12,mode:'cercle',txt:{a:'',ha:''},places:[],traitS:ressort(0),trou:1,arc:0,peindre(){},
 V:{pxm:ressort(J),ya:ressort(0),cy:ressort(300),x:ressort(0),z:ressort(0)},b:{x:0,y:3,z:0,vu:0,m:'sol'}});
PF.trois.monter(c);
assert(PF.trois.secours);
const couvre=(p,[X,Y])=>{
 if(p.ronds)return p.ronds.some(({a,b,r,d,f})=>{
  const an=((Math.atan2(Y-b,X-a)-d)%(Math.PI*2)+Math.PI*2)%(Math.PI*2);
  // Un arc plein est fermé par sa corde : ici un rond, ou sa moitié haute.
  return Math.hypot(X-a,Y-b)<=r&&(f-d>6.28||an<=f-d)});
 const [[a,b],[d,e]]=[p.points[0],p.points.at(-1)],u=d-a,v=e-b,q=u*u+v*v;
 const t=q?PF.clamp(((X-a)*u+(Y-b)*v)/q):0;
 return Math.hypot(X-a-t*u,Y-b-t*v)<=p.l};
const joueur=o=>({x:0,y:0,d:0,gr:1,cote:1,ge:[],role:'rond',arr:1,s:{x:1},ph:1.3,peau:'#dba278',ch:'#b04a22',cf:0,ba:0,sh:'#ffcf32',ten:PF.tenue('#1a4ac0','#ffffff',0),niv:0,...o});
const dessine=o=>{const j=joueur(o);c.j=c.fig=[j];c.aplat();return poses.slice()};
const couleur=(L,dx,dh)=>L.filter(p=>couvre(p,[200+dx*J,300-(TETE+dh)*J])).at(-1)?.c;
// Le milieu de la tête, au-dessus des pieds, pour un joueur debout.
const TETE=1.09,haut=[[-.08,.07],[0,.07],[.08,.07],[0,.15]],bas=[[-.08,-.07],[0,-.07],[.08,-.07],[0,-.13]];
const vues={'de face':Math.PI/2,'de profil':0,'de profil gauche':Math.PI,'de trois quarts':.8,'de dos':-Math.PI/2};
for(const [vue,d] of Object.entries(vues))for(let cf=0;cf<12;cf++){
 const L=dessine({d,cf}),qui=vue+', coiffure '+cf;
 assert.deepEqual(haut.map(p=>couleur(L,...p)),haut.map(()=>'#b04a22'),qui+' : le haut de la tête');
 assert.deepEqual(bas.map(p=>couleur(L,...p)),bas.map(()=>vue==='de dos'?'#b04a22':'#dba278'),qui+' : le bas de la tête');
}
// Debout, de face comme de dos : une chaussette sur chaque jambe, et le maillot
// porté par-dessus le short.
for(const vue of ['de face','de dos']){
 const L=dessine({d:vues[vue]}),au=h=>[-.105,.105].map(x=>L.filter(p=>couvre(p,[200+x*J,300-h*J])).at(-1)?.c);
 assert.deepEqual(au(.21),['#1a4ac0','#1a4ac0'],vue+' : les deux chaussettes');
 assert.deepEqual(au(.40),['#ffffff','#ffffff'],vue+' : le short');
 assert.deepEqual(au(.52),['#1a4ac0','#1a4ac0'],vue+' : le maillot par-dessus le short');
}
// Un joueur du dernier niveau, ou « toi », porte les mêmes couleurs que les autres.
const couleurs=o=>[...new Set(dessine({d:Math.PI/2,...o}).map(p=>p.c))].sort();
assert.deepEqual(couleurs({niv:4}),couleurs({niv:0}),'aucun accessoire au dernier niveau');
console.log('Dessin sans 3D : 60 têtes, des cheveux en haut et le visage dessous');
