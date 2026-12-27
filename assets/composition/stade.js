/* Copie de docs/refonte/sources/5-composition/stade.js : le même stade que la maquette. */
var PF=window.PF||(window.PF={});
/* stade.js : le grand stade de nuit de la vidéo.
   La carte graphique du téléphone dessine tout sur le moment : aucun film, aucune image de stade à télécharger.
   Les tribunes, les drapeaux, le tifo et les fumigènes prennent les couleurs du maillot du match, et l'écusson est celui du club.
   Tout se calcule à partir de l'heure de la vidéo : à un instant donné, l'image est toujours la même. Les distances sont en mètres, le rond central au milieu. */
(function(){
const PI=Math.PI;let graine=5;const de=()=>(graine=(graine*16807)%2147483647)/2147483647,entre=(a,b)=>a+(b-a)*de();
const rvb=h=>[1,3,5].map(i=>parseInt(h.slice(i,i+2),16)/255),clair=([r,g,b])=>.3*r+.59*g+.11*b;

/* ---------- les tribunes : deux étages tout autour, comme une cuvette aux angles ronds ---------- */
const HX=42,HY=61,RA=9;
/* un point de la tribune : u tourne autour du terrain (0 à 1 pour chaque morceau), o est la distance au bord de la cuvette */
const MORCEAUX=[['loin',(u,o)=>[HX-RA-u*2*(HX-RA),HY+o],()=>2*(HX-RA)],['angleG',(u,o)=>[-(HX-RA)-(RA+o)*Math.sin(u*PI/2),HY-RA+(RA+o)*Math.cos(u*PI/2)],o=>(RA+o)*PI/2],['angleD',(u,o)=>[HX-RA+(RA+o)*Math.sin(u*PI/2),HY-RA+(RA+o)*Math.cos(u*PI/2)],o=>(RA+o)*PI/2],
 ['gauche',(u,o)=>[-HX-o,HY-RA-u*(2*HY-2*RA-22)],()=>2*HY-2*RA-22],['droite',(u,o)=>[HX+o,HY-RA-u*(2*HY-2*RA-22)],()=>2*HY-2*RA-22]];
const RANGS=[];for(let i=0;i<20;i++)RANGS.push([1.5+i*.95,1.5+i*.48,0,.94]);for(let i=0;i<24;i++)RANGS.push([21+i*.92,14.4+i*.72,1,1.02]);
/* la grande toile du tifo suit la pente des deux étages */
const TOILE='float o=1.2+36.*s;vec3 p=vec3((a.x-.5)*L.x,61.+o,2.9+.47*o+.0068*o*o);';

const TETE='#version 300 es\nprecision highp float;precision highp int;\n',COM='uniform mat4 M;uniform vec2 S;uniform float t,jour;';
const HAS='float h1(float n){return fract(sin(n*91.345+1.7)*47453.5);}';
const PROGS={
/* la pelouse : celle de la page, au mètre près */
sol:['in vec2 a;out vec2 v;void main(){v=a;gl_Position=M*vec4(a,0.,1.);}',`uniform float plat,tuile,jour;uniform sampler2D herbe;in vec2 v;out vec4 c;
float bo(vec2 p,vec2 b){vec2 d=abs(p)-b;return length(max(d,0.))+min(max(d.x,d.y),0.);}float tr(float d){return clamp(.5-d/max(fwidth(d),1e-4),0.,1.);}float li(float x){return clamp(.5-(abs(x)-mix(.25,.17,plat))/max(fwidth(x),1e-4),0.,1.);}
void main(){vec2 q=abs(v);float r=length(v),s=length(vec2(v.x,q.y-41.5)),l=li(bo(v,vec2(34.,52.5)));l=max(l,li(v.y)*tr(q.x-34.));l=max(l,max(li(r-9.15),tr(r-.6)));
l=max(l,li(bo(vec2(v.x,q.y-44.25),vec2(20.16,8.25))));l=max(l,li(bo(vec2(v.x,q.y-49.75),vec2(9.16,2.75))));l=max(l,max(tr(s-.6),li(s-9.15)*tr(q.y-36.)));l=max(l,li(length(q-vec2(34.,52.5))-1.)*tr(max(q.x-34.,q.y-52.5)));
vec3 g=mix(vec3(.1686,.498,.251),vec3(.1412,.4392,.2235),step(1.,mod((55.-v.y)/10.5,2.)));vec4 h=texture(herbe,vec2(v.x+37.4,55.-v.y)/tuile);g=mix(g,h.rgb,h.a);
float de=max(q.x-37.4,q.y-55.),b=clamp(de/max(fwidth(de),1e-4)+.5,0.,1.);g=mix(g,vec3(.083,.262,.152),b);float hs=max(q.x-41.,q.y-60.);g=mix(g,vec3(.05,.07,.095),clamp(hs/max(fwidth(hs),1e-4)+.5,0.,1.));
float L=mix(mix(.085,1.04,jour)*(1.-.42*smoothstep(26.,70.,length(v*vec2(1.3,.92)))),1.,plat);c=vec4(mix(g*L,vec3(mix(mix(.2,1.,jour),1.,plat)),l),1.);}`],
/* ombres sous les joueurs, cercles quand ils se posent, ronds de lumière des projecteurs */
disque:['in vec2 a;in vec4 P;in vec4 K;out vec2 u;flat out vec4 k;void main(){u=a*2.;k=vec4(K.xyz,P.w);gl_Position=M*vec4(P.xy+a*2.*P.z,0.,1.);}',`in vec2 u;flat in vec4 k;out vec4 c;void main(){float d=length(u),w=fwidth(d);
if(k.x<.5){float s=1.-smoothstep(.55,1.,d);c=vec4(.012,.08,.04,1.)*s*k.w;}else if(k.x<1.5){float e=k.y;c=vec4(1.)*clamp(.5-(abs(d-.92)-e)/w,0.,1.)*k.w;}else{float s=max(0.,1.-d*d);c=vec4(vec3(1.,.97,.86)*s*s*k.w,0.);}}`],
/* le béton des gradins */
beton:['in vec3 a;in vec4 k;out vec4 v;void main(){v=vec4(k.rgb*mix(.3,1.,jour),1.)*k.a;gl_Position=M*vec4(a,1.);}','in vec4 v;out vec4 c;void main(){c=v;}'],
/* les panneaux lumineux, autour du terrain et entre les deux étages */
led:['in vec3 a;in vec3 k;out vec3 v;void main(){v=k;gl_Position=M*vec4(a,1.);}',`uniform vec3 C1,C2;uniform float t,jour;in vec3 v;out vec4 c;void main(){float x=v.x+(abs(v.y-.5)*2.2)-t*7.,b=smoothstep(.55,.8,cos(6.2832*x/26.)*.5+.5);vec3 k=mix(C1,C2,b);float e=smoothstep(0.,.12,v.y)*smoothstep(1.,.88,v.y);c=vec4(k*mix(.16,.9,jour)*(.35+.65*e),1.);}`],
/* les supporters */
foule:[HAS+`in vec2 a;in vec3 P;in vec4 D;uniform vec3 C1,C2;uniform float saut,tel,feuille,baisse,large;uniform vec4 F[8];uniform vec3 FC[8];out vec2 u,w;flat out vec3 m,p,k,e;flat out float l,b;
void main(){float g=h1(D.y*7.3+D.x),n=h1(D.y*3.1+.37),pr=step(P.y,-55.),f=D.z*smoothstep(0.,.05,feuille-D.w)*(1.-smoothstep(0.,.05,baisse-D.w));
vec4 c=M*vec4(P.xy,P.z+saut*max(0.,sin(t*7.2+D.y*6.283+P.x*.05))*.42*(1.-f),1.);vec2 T=mix(vec2(1.22,2.2)*(.9+.2*n),vec2(1.12*large,2.05*f),step(.5,f));c.xy+=S*vec2(a.x*T.x,(a.y+.5)*T.y);gl_Position=c;
u=vec2(((f>.5?8.:floor(D.x*7.99))+a.x+.5)/9.,.5-a.y);w=a;
m=g<.48?C1:g<.72?C2:vec3(.16,.2,.27)*(.6+1.1*n);m*=.8+.4*n;if(f>.5)m=mod(floor((P.x+2.6)/5.2),2.)<.5?C1:C2;
p=mix(vec3(.95,.79,.67),vec3(.42,.27,.17),n*n);k=mix(vec3(.1,.075,.06),vec3(.5,.35,.2),h1(D.y*5.)*h1(D.y*9.));
float h=mix(1.06,.3,smoothstep(2.,31.,P.z));l=mix(.05,h,jour)*mix(1.,.2,pr);if(f>.5)l=mix(.1,mix(1.,.62,smoothstep(3.,31.,P.z)),jour);
e=vec3(0.);for(int i=0;i<8;i++){vec3 d=P-F[i].xyz;e+=FC[i]*F[i].w*exp(-dot(d,d)*.018)*.7;}b=step(.76,n)*tel*(1.-pr)*(1.05+.65*sin(t*(2.+3.*g)+n*90.));}`,
`uniform sampler2D img;in vec2 u,w;flat in vec3 m,p,k,e;flat in float l,b;out vec4 c;void main(){vec4 x=texture(img,u);vec3 o=(x.r*m+x.g*p+x.b*k)*l+(x.r*m+x.g*p*.6)*e;vec2 d=(w-vec2(.0,.28))*vec2(1.,1.8);float z=b*exp(-dot(d,d)*26.);c=vec4(o+z*vec3(.92,.97,1.),max(x.a,z));}`],
/* la grande toile à l'écusson, qui monte dans la tribune */
toile:['in vec2 a;uniform float monte;uniform vec2 L;out vec2 u;out float v;void main(){float s=a.y*monte;'+TOILE+'float o1=sin(a.x*8.+t*2.1+s*5.)*.55+sin(a.x*3.-t*1.4+s*11.)*.4;p.z+=o1*smoothstep(0.,.06,monte);v=.92+.13*cos(a.x*8.+t*2.1+s*5.);u=vec2(a.x,monte-s);gl_Position=M*vec4(p,1.);}',
 'uniform sampler2D img;uniform float jour;in vec2 u;in float v;out vec4 c;void main(){vec4 x=texture(img,u);c=vec4(x.rgb*v*mix(.12,.96,jour),x.a);}'],
/* les drapeaux */
drapeau:['in vec2 a;in vec3 P;in vec4 D;uniform float drap;out vec2 u;out float v;flat out float g;void main(){float h=step(a.x,-.6),x=(a.x+.5)*(1.-h),y=.5-a.y,up=clamp(drap*1.6-D.w,0.,1.),b=sin(t*1.5+D.x),z0=P.z+1.4;up=1.-(1.-up)*(1.-up);vec3 p=vec3(P.x+b*.8*up+x*D.y*up,P.y,z0+3.6*up-y*D.y*.62*up+sin(t*4.4+D.x-x*3.2)*.4*x+b*.3*x);if(h>.5)p=vec3(P.x+b*.8*up*(1.-y)+(a.x+1.1)*.16,P.y,mix(P.z-.4,z0+3.75*up,1.-y));v=.82+.2*cos(t*4.4+D.x-x*3.2);u=vec2(x,y);g=h>.5?9.:D.z;gl_Position=M*vec4(p,1.);}',
 'uniform vec3 C1,C2;uniform float jour;in vec2 u;in float v;flat in float g;out vec4 c;void main(){float b=g<.5?step(.5,fract(u.x*2.5)):g<1.5?step(.34,u.y)*step(u.y,.67):step(.5,u.y);c=vec4((g>5.?vec3(.62,.66,.7):mix(C1,C2,b)*v)*mix(.12,1.,jour),1.);}'],
/* traits d'épaisseur réelle : buts, filets, hampes */
trait:['in vec2 a;in vec3 A,B;in vec4 K;in vec2 E;out vec4 v;void main(){vec4 p=M*vec4(A,1.),q=M*vec4(B,1.);if(p.w<.15||q.w<.15){gl_Position=vec4(2.,2.,0.,1.);return;}vec2 r=vec2(S.y/S.x,1.),x=p.xy/p.w,y=q.xy/q.w,d=normalize((y-x)*r+1e-6),n=vec2(-d.y,d.x)/r;vec4 c=mix(p,q,a.y+.5);float e=max(E.x*S.y/c.w,E.y);gl_Position=vec4(mix(x,y,a.y+.5)+n*a.x*e,0.,1.);v=vec4(K.rgb*mix(.25,1.,jour),1.)*K.a;}','in vec4 v;out vec4 c;void main(){c=v;}'],
/* lampes, flammes : une lueur douce */
halo:['in vec2 a;in vec4 P;in vec4 K;out vec2 u;flat out vec4 k;void main(){u=a*2.;k=K;vec4 c=M*vec4(P.xyz,1.);c.xy+=S*a*2.*P.w;gl_Position=c;}','in vec2 u;flat in vec4 k;out vec4 c;void main(){float d=length(u),m=max(0.,1.-d*d);c=vec4(k.rgb*m*m*(.25*m+exp(-d*d*k.a)),0.);}'],
/* les faisceaux des projecteurs */
faisceau:['in vec2 a;in vec3 A,B;in float G;out vec2 u;flat out float k;void main(){vec4 p=M*vec4(A,1.),q=M*vec4(B,1.);if(p.w<.15||q.w<.15){gl_Position=vec4(2.,2.,0.,1.);return;}vec2 r=vec2(S.y/S.x,1.),x=p.xy/p.w,y=q.xy/q.w,d=normalize((y-x)*r+1e-6),n=vec2(-d.y,d.x)/r;float f=a.y+.5,e=mix(2.6*S.y/p.w,17.*S.y/q.w,f);gl_Position=vec4(mix(x,y,f)+n*a.x*e,0.,1.);u=vec2(a.x*2.,f);k=G;}','in vec2 u;flat in float k;out vec4 c;void main(){float x=1.-u.x*u.x;c=vec4(vec3(.86,.93,1.)*x*x*smoothstep(0.,.1,u.y)*(1.-u.y)*k,0.);}'],
/* les fumigènes */
fumee:[HAS+`in vec2 a;in vec4 E,I;uniform float feu,fini;uniform vec3 CF[2];out vec2 u;flat out vec4 k;void main(){float T=t-feu-E.w-I.x*mix(.2,.118,step(.5,I.w)),r=I.w>.5?1.:0.,V=mix(4.4,2.6,r);float n=floor(T/V),b=T-n*V,q=b/V,g=I.y*6.283+n*2.4;if(T<0.||(r>.5&&t-b>fini)){gl_Position=vec4(2.,2.,0.,1.);return;}
vec3 p=E.xyz+vec3(b*mix(1.1,.4,r)+sin(g+b*.9)*2.4*q,sin(g*2.)*q,mix(25.,13.,r)*(1.-pow(1.-q,1.7)));float s=(1.+mix(8.6,5.2,r)*pow(q,.68))*2.;vec4 c=M*vec4(p,1.);float A=g+b*.35;mat2 R=mat2(cos(A),sin(A),-sin(A),cos(A));c.xy+=S*(R*a)*s;gl_Position=c;u=a+.5;
vec3 f=CF[int(I.z)];float o=min(1.,q*12.)*pow(1.-q,.95)*mix(1.,.8,r);k=vec4(mix(f*1.15+.1,f*.74,smoothstep(0.,.4,q))*mix(.6,1.,jour),min(1.,o*1.25));}`,'uniform sampler2D img;in vec2 u;flat in vec4 k;out vec4 c;void main(){float x=texture(img,u).a*k.a;c=vec4(k.rgb*x,x);}'],
/* les gerbes d'étincelles, au bord du terrain, quand une ligne se pose */
gerbe:[HAS+`in vec2 a;in vec4 G;uniform float tir;out float v;flat out vec3 k;vec3 ou(vec4 o,float b,float g,float h){float x=h1(g+h)*6.283,n=h1(g*1.7+h);return o.xyz+vec3(cos(x)*n*2.6,sin(x)*n*2.6,mix(17.,30.,h1(g*2.3)))*b-vec3(0.,0.,9.*b*b);}
void main(){vec4 o=vec4((G.x-2.5)*12.4,57.2,.3,tir+abs(G.x-2.5)*.07);float b=t-o.w-G.z*1.15,L=.8+.95*h1(G.y*4.7);if(b<0.||b>L){gl_Position=vec4(2.,2.,0.,1.);return;}vec4 p=M*vec4(ou(o,b,G.y,G.x),1.),q=M*vec4(ou(o,max(0.,b-.07),G.y,G.x),1.);if(p.w<.15||q.w<.15){gl_Position=vec4(2.,2.,0.,1.);return;}
vec2 r=vec2(S.y/S.x,1.),x=p.xy/p.w,y=q.xy/q.w,d=normalize((y-x)*r+1e-6),n=vec2(-d.y,d.x)/r;gl_Position=vec4(mix(x,y,a.y+.5)+n*a.x*max(.24*S.y/p.w,.0056),0.,1.);v=.5-a.y;k=mix(vec3(1.,.93,.72),vec3(1.,.55,.14),b/L)*(1.-b/L*b/L)*1.3;}`,'in float v;flat in vec3 k;out vec4 c;void main(){c=vec4(k*(.35+.65*v),0.);}'],
/* le feu d'artifice, au-dessus du toit, pendant que le tifo se déploie : une traînée monte, puis une boule s'ouvre */
bouquet:[HAS+`in vec2 a;in vec4 G;uniform vec4 O[7];uniform vec3 CF[2];out float v;flat out vec3 k;
vec3 ou(vec3 o,float b,vec3 d,float m){return m>.5?vec3(o.xy,mix(o.z,36.,min(1.,-b/.55)*min(1.,-b/.55))):o+d*(1.-exp(-3.*b))-vec3(0.,0.,2.6*b*b);}
void main(){vec4 o=O[int(G.x)];float b=t-o.w,L=1.15+.75*h1(G.y*5.1),z=2.*h1(G.y*3.3)-1.,f=6.283*h1(G.y*8.7),R=mix(11.,13.5,h1(G.y*2.9));vec3 d=vec3(vec2(cos(f),sin(f))*sqrt(1.-z*z),z)*R;
if(G.w>.5?(b<-.55||b>0.):(b<0.||b>L)){gl_Position=vec4(2.,2.,0.,1.);return;}vec4 p=M*vec4(ou(o.xyz,b,d,G.w),1.),q=M*vec4(ou(o.xyz,G.w>.5?max(-.55,b-.12):max(0.,b-.13),d,G.w),1.);
vec2 r=vec2(S.y/S.x,1.),x=p.xy/p.w,y=q.xy/q.w,e=normalize((y-x)*r+1e-6),n=vec2(-e.y,e.x)/r;gl_Position=vec4(mix(x,y,a.y+.5)+n*a.x*.0052,0.,1.);v=.5-a.y;int c=int(mod(G.x,3.));
vec3 g=c==2?vec3(1.,.8,.42):CF[c];float u=b/L;k=G.w>.5?vec3(1.,.85,.6)*.8:mix(vec3(1.),g*1.15+.06,smoothstep(0.,.22,u))*pow(1.-u,.8)*(u>.62?.45+.55*step(.5,fract(t*11.+G.y*7.)):1.)*1.15;}`,'in float v;flat in vec3 k;out vec4 c;void main(){c=vec4(k*(.12+.88*v*v),0.);}'],
/* les confettis, quand le onze est complet */
confetti:[HAS+`in vec2 a;in vec4 G;uniform float conf;uniform vec3 C1,C2;out vec3 k;void main(){float T=conf-G.w*.55;if(T<0.){gl_Position=vec4(2.,2.,0.,1.);return;}float g=G.z*6.283;vec3 p=vec3(G.x+sin(T*2.2+g)*1.6,G.y+cos(T*1.7+g)*1.6,34.-T*(7.+5.*G.w));if(p.z<0.)p.z=0.;vec4 c=M*vec4(p,1.);float A=g+T*(2.+3.*G.w);mat2 R=mat2(cos(A),sin(A),-sin(A),cos(A));c.xy+=S*(R*(a*vec2(1.5,.95*abs(cos(T*5.+g)))));gl_Position=c;float z=h1(G.z*8.);float o=1.-smoothstep(1.7,2.5,conf);k=(z<.55?C1:C2)*(.85+.3*G.w)*o;}`,'in vec3 k;out vec4 c;void main(){c=vec4(k,max(k.r,max(k.g,k.b)));}']};

/* ---------- les petites images, dessinées une fois ---------- */
const toile=(w,h)=>{const c=document.createElement('canvas');c.width=w;c.height=h;return c};
/* huit supporters et une feuille de tifo. Rouge = le maillot, vert = la peau, bleu = les cheveux : la vraie couleur est choisie ensuite, pour chacun */
function planche(){
 const W=48,H=88,c=toile(W*9,H),g=c.getContext('2d'),U=36,l=(x,L,w,k)=>{g.beginPath();L.forEach((p,i)=>g[i?'lineTo':'moveTo'](x+p[0]*U,H-3-p[1]*U));g.strokeStyle=k;g.lineWidth=w*U;g.lineCap=g.lineJoin='round';g.stroke()};
 for(let i=0;i<8;i++){const x=W*(i+.5),haut=i%8<3;l(x,[[0,.12],[0,.75]],.42,'#000028');
  if(haut){l(x,[[-.2,1.3],[-.4,1.62],[-.36,2]],.15,'#f00');l(x,[[.2,1.3],[.4,1.62],[.36,2]],.15,'#f00');l(x,[[-.36,2.05],[-.36,2.1]],.14,'#0f0');l(x,[[.36,2.05],[.36,2.1]],.14,'#0f0')}
  else if(i<5){l(x,[[-.24,1.28],[-.44,1.5],[-.2,1.72]],.15,'#f00');l(x,[[.24,1.28],[.44,1.5],[.2,1.72]],.15,'#f00')}
  else{l(x,[[-.27,1.24],[-.33,.8]],.15,'#f00');l(x,[[.27,1.24],[.33,.8]],.15,'#f00')}
  l(x,[[0,.8],[0,1.2]],.5,'#f00');g.beginPath();g.arc(x,H-3-1.62*U,.2*U,0,7);g.fillStyle='#00f';g.fill();g.beginPath();g.arc(x,H-3-1.58*U,.165*U,0,7);g.fillStyle='#0f0';g.fill();
  if(i===1||i===2)l(x,[[-.42,2.08],[.42,2.08]],.2,'#f00')}
 g.fillStyle='#f00';g.fillRect(W*8+3,2,W-6,H-4);return c}
function boules(){const c=toile(128,128),g=c.getContext('2d');graine=23;for(let i=0;i<26;i++){const a=i*2.4,d=Math.sqrt(i/26)*36,x=64+d*Math.cos(a),y=64+d*Math.sin(a),R=entre(13,25),s=g.createRadialGradient(x,y,0,x,y,R),f=entre(.2,.42);s.addColorStop(0,`rgba(255,255,255,${f})`);s.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=s;g.fillRect(0,0,128,128)}return c}

/* une couleur sombre ne se verrait pas la nuit : on l'éclaircit juste ce qu'il faut, sans changer sa teinte */
const visible=c=>{const k=clair(c);if(k>=.2)return c;const v=c.map(x=>x*Math.min(1/Math.max(...c,.001),.2/Math.max(k,.02)));return v.map(x=>x+Math.max(0,.2-clair(v)))};
/* un fumigène est toujours vif. Le noir et le gris foncé n'en donnent pas : ce sera du blanc */
const vive=c=>{const M=Math.max(...c);return M<.34&&M-Math.min(...c)<.14?null:c.map(x=>x*Math.max(1,.82/M))};
/* un maillot d'une seule couleur : la deuxième est la même, plus claire ou plus foncée */
const paire=(a,b)=>Math.hypot(...a.map((x,i)=>x-b[i]))>.2?[a,b]:[a,a.map(x=>clair(a)>.5?x*.68:x+(1-x)*.45)];

function cree(cv,o){
 const g=cv.getContext('webgl2',{alpha:false,antialias:true,powerPreference:'high-performance',depth:false,stencil:false});if(!g)return null;
 const P={},R=[];let coupe=0;
 for(const n in PROGS){const p=g.createProgram();for(const[k,s]of[[g.VERTEX_SHADER,COM+PROGS[n][0]],[g.FRAGMENT_SHADER,PROGS[n][1]]]){const x=g.createShader(k);g.shaderSource(x,TETE+s);g.compileShader(x);g.attachShader(p,x);R.push(x)}
  ['a','P','D','K','A','B','E','I','G','k'].forEach((x,i)=>g.bindAttribLocation(p,i,x));g.linkProgram(p);P[n]={p,u:{}}}
 for(const n in P){const p=P[n].p;if(!g.getProgramParameter(p,g.LINK_STATUS))throw new Error('stade : '+n+' '+R.map(x=>g.getShaderInfoLog(x)).filter(Boolean).join(' ').slice(0,300)+(g.getProgramInfoLog(p)||''));for(let i=g.getProgramParameter(p,g.ACTIVE_UNIFORMS)-1;i>=0;i--){const x=g.getActiveUniform(p,i).name.replace('[0]','');P[n].u[x]=g.getUniformLocation(p,x)}}
 const LOC={a:0,P:1,D:2,K:3,A:4,B:5,E:6,I:7,G:8,k:9};
 /* une forme : ses sommets, puis ce qui change d'un exemplaire à l'autre */
 const tampon=(d,m=g.STATIC_DRAW)=>{const b=g.createBuffer();g.bindBuffer(g.ARRAY_BUFFER,b);g.bufferData(g.ARRAY_BUFFER,d,m);return b};
 const forme=(L,mode,n)=>{const v=g.createVertexArray();g.bindVertexArray(v);for(const[nom,b,t,pas=0,de=0,div=0,k=g.FLOAT,nor=false]of L){g.bindBuffer(g.ARRAY_BUFFER,b);g.enableVertexAttribArray(LOC[nom]);g.vertexAttribPointer(LOC[nom],t,k,nor,pas,de);g.vertexAttribDivisor(LOC[nom],div)}return{v,mode,n}};
 const CARRE=tampon(new Float32Array([-.5,-.5,.5,-.5,-.5,.5,.5,.5])),BANDE=g.TRIANGLE_STRIP,TRI=g.TRIANGLES;
 const grille=(nx,ny,x0=0,y0=0)=>{const L=[];for(let i=0;i<nx;i++)for(let j=0;j<ny;j++){const q=(a,b)=>L.push(a/nx+x0,b/ny+y0);q(i,j);q(i+1,j);q(i,j+1);q(i+1,j);q(i+1,j+1);q(i,j+1)}return new Float32Array(L)};
 const texture=(c,mip,rep)=>{const x=g.createTexture();g.bindTexture(g.TEXTURE_2D,x);g.pixelStorei(g.UNPACK_PREMULTIPLY_ALPHA_WEBGL,mip!==2);g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,c);if(mip)g.generateMipmap(g.TEXTURE_2D);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,mip?g.LINEAR_MIPMAP_LINEAR:g.LINEAR);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MAG_FILTER,g.LINEAR);for(const w of[g.TEXTURE_WRAP_S,g.TEXTURE_WRAP_T])g.texParameteri(g.TEXTURE_2D,w,rep?g.REPEAT:g.CLAMP_TO_EDGE);return x};

 /* --- les couleurs --- */
 const[c1,c2]=paire(visible(rvb(o.c1)),visible(rvb(o.c2))),CF=[rvb(o.c1),rvb(o.c2)].map(vive).filter(Boolean);if(!CF.length)CF.push([.95,.95,.95]);if(CF.length<2)CF.push(CF[0]);

 /* --- la foule. Une place sur cent reste vide, et des escaliers coupent les tribunes --- */
 graine=5;const N=[],NP=[];
 RANGS.forEach(([ec,z,et,pas],r)=>{for(const[nom,f,L]of MORCEAUX){const l=L(ec),n=Math.floor(l/pas);for(let i=0;i<n;i++){const u=(i+.5)/n,[x,y]=f(u,ec),es=nom[0]==='a'?u*l*(RA+10)/(RA+ec):nom==='loin'?x+100:y+100;if((es+3)%13.2<1.25||de()<.012)continue;N.push([x+entre(-.12,.12),y,z,nom==='loin'||nom[0]==='a'&&Math.abs(x)<52?1:0,Math.min(.95,Math.abs(x)/56+de()*.1)])}}});
 /* devant, derrière notre but : on est au milieu d'eux, de dos */
 for(let r=0;r<26;r++)for(let x=-34+r*.55;x<34-r*.55;x+=entre(.8,1.12))NP.push([x+(r%2)*.4,-60.4-r*1.02,1.2+r*.44,0,1]);
 N.sort((a,b)=>b[1]-a[1]||b[2]-a[2]);const gens=L=>{const b=new ArrayBuffer(L.length*16),f=new Float32Array(b),q=new Uint8Array(b);L.forEach(([x,y,z,k,w],i)=>{f.set([x,y,z],i*4);q.set([de()*255,de()*255,k*255,w*255],i*16+12)});const T=tampon(b),f1=p=>forme([['a',CARRE,2],['P',T,3,16*p,0,1],['D',T,4,16*p,12,1,g.UNSIGNED_BYTE,true]],BANDE,4),s=f1(1);s.i=L.length;/* un supporter sur deux, pour un téléphone fatigué */s.moitie=()=>{const m=f1(2);m.i=L.length>>1;m.large=2.3;return m};return s};
 let FL=gens(N),FP=gens(NP);

 /* --- les gradins, les panneaux lumineux --- */
 const B=[],E=[],bande=(o0,z0,o1,z1,k0,k1)=>{for(const[nom,f]of MORCEAUX){const n=nom[0]==='a'?7:1;for(let i=0;i<n;i++){const a=f(i/n,o0),b=f((i+1)/n,o0),c=f(i/n,o1),d=f((i+1)/n,o1),s=(p,z,k)=>B.push(p[0],p[1],z,...k);s(a,z0,k0);s(b,z0,k0);s(c,z1,k1);s(b,z0,k0);s(d,z1,k1);s(c,z1,k1)}}};
 const k=(r,v,b,a=1)=>[r/255,v/255,b/255,a];bande(0,0,0,1.5,k(20,27,36),k(28,37,48));bande(0,1.5,20.5,11.2,k(26,34,44),k(20,27,36));bande(20.5,13.6,43,31.5,k(18,24,32),k(11,15,20));bande(43,31.5,43,36.5,k(15,20,27),k(11,15,20));bande(43,36.5,27,40,k(13,18,24),k(30,39,50));bande(27,40,27,41.1,k(60,73,88),k(46,57,70));
 const led=(o0,z0,o1,z1,e)=>{let u=0;for(const[nom,f,L]of MORCEAUX){const n=nom[0]==='a'?7:1,l=L(o0);for(let i=0;i<n;i++){const a=f(i/n,o0),b=f((i+1)/n,o0),c=f(i/n,o1),d=f((i+1)/n,o1),ua=u+l*i/n,ub=u+l*(i+1)/n,s=(p,z,x,y)=>E.push(p[0],p[1],z,x,y,e);s(a,z0,ua,0);s(b,z0,ub,0);s(c,z1,ua,1);s(b,z0,ub,0);s(d,z1,ub,1);s(c,z1,ua,1)}u+=l}};
 led(20.4,11.3,20.7,13.5,.55);
 /* les panneaux au bord du terrain */
 const pan=(x0,y0,x1,y1)=>{const l=Math.hypot(x1-x0,y1-y0),s=(x,y,z,u,v)=>E.push(x,y,z,u,v,1);s(x0,y0,0,0,0);s(x1,y1,0,l,0);s(x0,y0,1.1,0,1);s(x1,y1,0,l,0);s(x1,y1,1.1,l,1);s(x0,y0,1.1,0,1)};const nR=E.length/6;pan(-37,58.4,37,58.4);pan(-39.6,-50,-39.6,56);pan(39.6,56,39.6,-50);
 const bB=tampon(new Float32Array(B)),bE=tampon(new Float32Array(E)),FB=forme([['a',bB,3,28,0],['k',bB,4,28,12]],TRI,B.length/7),FE=forme([['a',bE,3,24,0],['k',bE,3,24,12]],TRI,E.length/6);FE.r=nR;

 /* --- les buts, les poteaux de corner, les hampes --- */
 const TR=[],tr=(A,Z,w,m,c)=>TR.push(...A,...Z,...c,w,m),BL=[1,1,1,1],FI=[1,1,1,.34],drap=[];
 for(const s of[1,-1]){const y=52.5*s,f=y+2.4*s,x=3.66,z=2.44,mm=(a,b,e)=>a+(b-a)*e;for(let i=0;i<=8;i++){const u=mm(-x,x,i/8);tr([u,y,z],[u,mm(y,f,.42),z],.05,.0016,FI);tr([u,mm(y,f,.42),z],[u,f,0],.05,.0016,FI)}for(let i=1;i<=4;i++){const w=i/4.4,yy=mm(y,f,.42+w*.58),zz=z*(1-w);tr([-x,yy,zz],[x,yy,zz],.05,.0016,FI);tr([-x,y,zz],[-x,yy,zz],.05,.0016,FI);tr([x,y,zz],[x,yy,zz],.05,.0016,FI)}tr([-x,y,0],[-x,y,z],.16,.0036,BL);tr([x,y,0],[x,y,z],.16,.0036,BL);tr([-x-.06,y,z],[x+.06,y,z],.16,.0036,BL);for(const c of[-34,34])tr([c,y,0],[c,y,1.7],.07,.0024,BL)}
 graine=41;for(const[x,r,p]of[[-37,2,1],[-30,7,0],[-24.5,1,2],[24.5,2,0],[30,6,1],[37,1,2],[-19.5,22,1],[-31,25,0],[31,24,2],[20.5,23,1]]){const[ec,z]=RANGS[r];drap.push(x,HY+ec,z,entre(0,6),entre(4.6,6.2),p,entre(0,.6))}
 for(const[y,r,p]of[[44,3,0],[30,2,2],[15,4,1],[36,24,1]])for(const s of[-1,1]){const[ec,z]=RANGS[r];drap.push(s*(HX+ec),y,z,entre(0,6),entre(4.4,5.6),(p+(s>0))%3,entre(0,.6))}
 const bT=tampon(new Float32Array(TR)),FT=forme([['a',CARRE,2],['A',bT,3,48,0,1],['B',bT,3,48,12,1],['K',bT,4,48,24,1],['E',bT,2,48,40,1]],BANDE,4);FT.i=TR.length/12;
 const gD=new Float32Array([...grille(8,3,-.5,-.5),-1.6,-.5,-.6,-.5,-1.6,.5,-.6,-.5,-.6,.5,-1.6,.5]),bD=tampon(new Float32Array(drap)),FD=forme([['a',tampon(gD),2],['P',bD,3,28,0,1],['D',bD,4,28,12,1]],TRI,gD.length/2);FD.i=drap.length/7;
 const gL=grille(16,18),FO=forme([['a',tampon(gL),2]],TRI,gL.length/2);

 /* --- les fumigènes : six dans la tribune d'en face, deux tout près de nous --- */
 const FEUX=[[-33,3,.0],[-22,7,.22],[-13.5,2,.5],[13.5,3,.12],[22,8,.4],[33,2,.62]].map(([x,r,d],i)=>({x,y:HY+RANGS[r][0],z:RANGS[r][1]+2.2,d,c:i%2})),PRES=[[-15.5,-61,3.4,-.7],[15.5,-61,3.4,-.5]].map(([x,y,z,d],i)=>({x,y,z,d,c:i%2,pres:1}));
 const TOUS=[...FEUX,...PRES],S1=[],S2=[];for(const[L,T]of[[FEUX,S1],[PRES,S2]])for(const f of L)for(let i=0;i<22;i++)T.push(f.x,f.y,f.z,f.d,i,de(),f.c,f.pres||0);
 const fum=L=>{const b=tampon(new Float32Array(L)),f=forme([['a',CARRE,2],['E',b,4,32,0,1],['I',b,4,32,16,1]],BANDE,4);f.i=L.length/8;return f},FS=fum(S1),FS2=fum(S2);
 const G1=[],G2=[];for(let i=0;i<6;i++)for(let j=0;j<110;j++)G1.push(i,de()*9,de(),0);for(let i=0;i<260;i++)G2.push(entre(-38,38),entre(-56,56),de(),de());
 const G3=[];for(let i=0;i<7;i++){for(let j=0;j<74;j++)G3.push(i,de()*9,0,0);G3.push(i,0,0,1)}
 const quatre=L=>{const f=forme([['a',CARRE,2],['G',tampon(new Float32Array(L)),4,16,0,1]],BANDE,4);f.i=L.length/4;return f},FG=quatre(G1),FC=quatre(G2),FQ=quatre(G3),CIEL=[[-27,112,55,0],[24,116,58,.3],[-3,120,61,.62],[42,110,53,.95],[-45,110,54,1.18],[13,114,57,1.55],[-16,116,59,1.8]];
 /* ce qui change à chaque image : quelques ronds, quelques lueurs, quelques faisceaux */
 const vif=(n,k)=>{const b=tampon(n*k*4,g.DYNAMIC_DRAW);return{b,d:new Float32Array(n*k),k}},V1=vif(48,8),V2=vif(64,8),V3=vif(8,7);
 const F1=forme([['a',CARRE,2],['P',V1.b,4,32,0,1],['K',V1.b,4,32,16,1]],BANDE,4),F2=forme([['a',CARRE,2],['P',V2.b,4,32,0,1],['K',V2.b,4,32,16,1]],BANDE,4),F3=forme([['a',CARRE,2],['A',V3.b,3,28,0,1],['B',V3.b,3,28,12,1],['G',V3.b,1,28,24,1]],BANDE,4);
 const FSOL=forme([['a',tampon(new Float32Array([-90,-110,90,-110,-90,110,90,110])),2]],BANDE,4);

 const T1=texture(planche(),1),T2=texture(boules(),1),T3=texture(o.ecu,1);let T4=null;
 /* --- un dessin --- */
 let ici=null;const M=new Float32Array(16),un=(n,v)=>{const l=ici.u[n];if(l!==undefined)Array.isArray(v)?g['uniform'+v.length+'f'](l,...v):g.uniform1f(l,v)};
 const img=(n,x,i)=>{g.activeTexture(g.TEXTURE0+i);g.bindTexture(g.TEXTURE_2D,x);g.uniform1i(ici.u[n],i)};
 function prend(n,C,e){ici=P[n];g.useProgram(ici.p);g.uniformMatrix4fv(ici.u.M,false,M);un('S',[2*C.s/o.w,2*C.s/o.h]);un('t',e.t);un('jour',e.jour);un('C1',c1);un('C2',c2)}
 const trace=(f,i)=>{g.bindVertexArray(f.v);if(i===undefined)g.drawArrays(f.mode,0,f.n);else if(i>0)g.drawArraysInstanced(f.mode,0,f.n,i);appels++};let appels=0;
 const envoie=(V,L)=>{const n=Math.min(L.length/V.k,V.d.length/V.k);V.d.set(L.length>V.d.length?L.slice(0,V.d.length):L);g.bindBuffer(g.ARRAY_BUFFER,V.b);g.bufferSubData(g.ARRAY_BUFFER,0,V.d,0,n*V.k);return n};
 g.enable(g.BLEND);g.blendFunc(g.ONE,g.ONE_MINUS_SRC_ALPHA);

 function dessine(C,e){
  if(g.isContextLost())return;appels=0;const si=Math.sin(C.th),co=Math.cos(C.th),p=C.p,a=2*C.s/o.w,b=2*C.s/o.h,ox=2*C.cx/o.w-1,oy=1-2*C.cy/o.h,w0=1-C.y*si*p,wy=si*p,wz=-co*p;
  M.set([a,0,0,0, ox*wy,b*co+oy*wy,wy,wy, ox*wz,b*si+oy*wz,wz,wz, -a*C.x+ox*w0,-b*C.y*co+oy*w0,w0-.24,w0]);
  g.viewport(0,0,cv.width,cv.height);g.clearColor(11/255,15/255,20/255,1);g.clear(g.COLOR_BUFFER_BIT);const stade=e.plat<1;
  prend('sol',C,e);un('plat',e.plat);un('tuile',o.tuile);if(o.herbe()&&!T4)T4=texture(o.herbe(),2,1);if(T4)img('herbe',T4,3);else{if(!coupe){coupe=texture(toile(1,1),0)}img('herbe',coupe,3)}trace(FSOL);
  if(e.ronds.length){prend('disque',C,e);trace(F1,envoie(V1,e.ronds))}
  if(!stade){if(e.conf>0&&e.conf<2.6){prend('confetti',C,e);un('conf',e.conf);trace(FC,FC.i)}return}
  /* le ciel d'abord : le feu d'artifice éclate derrière le toit */
  const fa=e.t-e.fete;if(fa>-.6&&fa<4){prend('bouquet',C,e);g.uniform4fv(ici.u.O,CIEL.flatMap(([x,y,z,d])=>[x,y,z,e.fete+d]));g.uniform3fv(ici.u.CF,CF.slice(0,2).flat());trace(FQ,FQ.i);
   const E=[];CIEL.forEach(([x,y,z,d],i)=>{const b=fa-d;if(b>0&&b<.9){const c=i%3===2?[1,.8,.42]:CF[i%3],v=(1-b/.9)**2;E.push(x,y,z,24,c[0]*v*.5,c[1]*v*.5,c[2]*v*.5,3)}});if(E.length){prend('halo',C,e);trace(F2,envoie(V2,E))}}
  /* la tribune, du fond vers nous */
  prend('beton',C,e);trace(FB);prend('led',C,e);g.bindVertexArray(FE.v);g.drawArrays(TRI,0,FE.r);
  const feux=[];for(let i=0;i<8;i++){const f=TOUS[i],T=e.t-e.feu-f.d;feux.push(T>0&&!(f.pres&&e.t>e.fini)?Math.min(1,T*5)*(.82+.18*Math.sin(e.t*41+i*7)):0)}
  prend('foule',C,e);un('saut',e.saut);un('tel',e.tel);un('feuille',e.feuille);un('baisse',e.baisse);un('large',FL.large||1);g.uniform4fv(ici.u.F,TOUS.flatMap((f,i)=>[f.x,f.y,f.z,feux[i]]));g.uniform3fv(ici.u.FC,TOUS.flatMap(f=>CF[f.c]));img('img',T1,0);trace(FL,FL.i);
  if(e.toile>0){prend('toile',C,e);un('monte',e.toile);un('L',[34,41]);img('img',T3,0);trace(FO)}
  if(e.drap>0){prend('drapeau',C,e);un('drap',e.drap);trace(FD,FD.i)}
  const H=[];for(let i=0;i<8;i++)if(feux[i]>0&&i<6){const f=FEUX[i],c=CF[f.c];H.push(f.x,f.y,f.z,6.5,c[0]*feux[i]*.72,c[1]*feux[i]*.72,c[2]*feux[i]*.72,3,f.x,f.y,f.z,1.5,feux[i]*.95,feux[i]*.8,feux[i]*.6,9)}
  /* les rampes de projecteurs, en haut des tribunes */
  e.lampes.forEach((v,i)=>{const x=[-41,-14,14,41][i],y=87.8;for(let j=0;j<6;j++)H.push(x+(j-2.5)*2.7,y,40.4,.9+1.5*v,v,v*.98,v*.92,12);H.push(x,y,40,19*v+.01,.42*v,.45*v,.5*v,2.2)});
  prend('halo',C,e);trace(F2,envoie(V2,H));
  if(e.t>e.feu){prend('fumee',C,e);un('feu',e.feu);un('fini',e.fini);g.uniform3fv(ici.u.CF,CF.slice(0,2).flat());img('img',T2,0);trace(FS,FS.i)}
  prend('led',C,e);g.bindVertexArray(FE.v);g.drawArrays(TRI,FE.r,FE.n-FE.r);prend('trait',C,e);trace(FT,FT.i);
  if(e.faisceaux.length){prend('faisceau',C,e);trace(F3,envoie(V3,e.faisceaux))}
  if(e.t-e.tir<2.6){prend('gerbe',C,e);un('tir',e.tir);trace(FG,FG.i)}
  /* tout près de nous */
  prend('foule',C,e);un('saut',e.saut);un('tel',0);un('feuille',0);un('baisse',0);g.uniform4fv(ici.u.F,TOUS.flatMap((f,i)=>[f.x,f.y,f.z,feux[i]]));g.uniform3fv(ici.u.FC,TOUS.flatMap(f=>CF[f.c]));img('img',T1,0);trace(FP,FP.i);
  if(e.t>e.feu&&e.t<e.fini+4.4){prend('fumee',C,e);un('feu',e.feu);un('fini',e.fini);g.uniform3fv(ici.u.CF,CF.slice(0,2).flat());img('img',T2,0);trace(FS2,FS2.i)}
  if(e.conf>0&&e.conf<2.6){prend('confetti',C,e);un('conf',e.conf);trace(FC,FC.i)}}
 return{dessine,get appels(){return appels},get gens(){return FL.i+FP.i},
  /* le téléphone peine : d'abord une image moins fine, puis un supporter sur deux */
  niveau:0,allege(){this.niveau++;if(this.niveau===1){const k=1.25*o.w/cv.width;if(k<1){cv.width=Math.round(cv.width*k);cv.height=Math.round(cv.height*k)}}else if(this.niveau===2){FL=FL.moitie();FP=FP.moitie()}},
  fin(){const x=g.getExtension('WEBGL_lose_context');if(x)x.loseContext()}}}
PF.stade={cree};
})();
