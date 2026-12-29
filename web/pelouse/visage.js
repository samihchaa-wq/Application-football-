/* Image fixe du joueur de la Brésilienne. Le gros plan reste indépendant de
   sa taille. En pied, le cadre et la ligne de sol sont communs aux 5 tailles. */
(function(){
const T=window.TROIS;
let rendu;
function creer(){
 const cv=document.createElement('canvas');
 const gl=new T.WebGLRenderer({canvas:cv,antialias:true,alpha:true,preserveDrawingBuffer:true});
 const sc=new T.Scene(),cam=new T.PerspectiveCamera(40,1,.1,200);
 cam.up.set(0,0,-1);cam.position.set(0,100,0);cam.lookAt(0,0,0);
 gl.setClearColor(0,0);
 cv.addEventListener('webglcontextlost',e=>{e.preventDefault();rendu=null});
 return {cv,gl,sc,cam,dessine:window.PF.trois.portrait(sc)};
}
window.PFVisage={image(w,h,d,a){
 if(rendu===undefined||rendu===null){
  try{rendu=creer()}catch(e){rendu=false;console.warn('avatar',e)}
 }
 if(!rendu)return '';
 const {cv,gl,sc,cam,dessine}=rendu;
 const p=h/(a.entier?1.95:.74),z=a.entier?-.765:-1.30*Math.sin(Math.PI/3);
 gl.setPixelRatio(d);gl.setSize(w,h,false);cam.position.set(0,100,z);
 cam.projectionMatrix.makeOrthographic(-w/2/p,w/2/p,h/2/p,-h/2/p,.1,200);
 cam.projectionMatrixInverse.copy(cam.projectionMatrix).invert();
 dessine(a,p);gl.render(sc,cam);
 return cv.toDataURL('image/png');
}};
})();
