/* Le rond : jusqu'à vingt joueurs légers autour du ballon, vus d'un peu haut. Ils respirent, changent d'appui, se regardent, clignent des yeux. Personne ne joue encore. */
import * as T from 'three';
import { Squelette, poseVie } from './poses.js';
import { ballon } from './balle.js';
export const RAYON = 2.95;
const HANCHES = [2, 6, 9, 13, 17];
const PI2 = Math.PI * 2,
  al = (a, b) => a + Math.random() * (b - a),
  borne = (x, a, b) => Math.max(a, Math.min(b, x));
/* l'herbe, la nuit : deux tons de tonte, le rond central, la ligne médiane et son point, et le bord qui se perd dans le noir */
function herbe() {
  const g = new T.CircleGeometry(5.2, 48);
  g.rotateX(-Math.PI / 2);
  const m = new T.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    uniforms: {},
    vertexShader:
      'varying vec2 vP;void main(){vP=position.xz;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
    fragmentShader: `varying vec2 vP;float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}float v(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+1.),f.x),f.y);}
  void main(){float d=length(vP),px=fwidth(d),b=vP.y/1.15+.5,e=fwidth(b),s=abs(fract(b*.5)-.5)*2.;vec3 c=mix(vec3(.0125,.070,.030),vec3(.0165,.090,.039),smoothstep(.5-e,.5+e,s));
   float fin=smoothstep(.030,.008,fwidth(vP.x)+fwidth(vP.y));c*=1.+(v(vP*vec2(46.,19.))-.5)*.28*fin+(v(vP*3.1)-.5)*.16;
   float py=fwidth(vP.y),l=max(max(smoothstep(.040+px,.040,abs(d-${RAYON.toFixed(2)})),smoothstep(.040+py,.040,abs(vP.y))),smoothstep(.115+px,.115,d));c=mix(c,vec3(.62,.66,.64),l*.80);gl_FragColor=vec4(c,1.-smoothstep(3.6,5.15,d));
   #include <colorspace_fragment>
  }`,
  });
  m.toneMapped = false;
  const M = new T.Mesh(g, m);
  M.renderOrder = -3;
  return M;
}
/* toutes les ombres au sol, en un seul dessin */
function ombres(n) {
  const g = new T.PlaneGeometry(2, 2);
  g.rotateX(-Math.PI / 2);
  const f = new T.InstancedBufferAttribute(new Float32Array(n), 1);
  g.setAttribute('aF', f);
  const m = new T.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    vertexShader:
      'attribute float aF;varying vec2 vP;varying float vF;void main(){vP=position.xz;vF=aF;gl_Position=projectionMatrix*modelViewMatrix*instanceMatrix*vec4(position,1.);}',
    fragmentShader:
      'varying vec2 vP;varying float vF;void main(){float q=dot(vP,vP);gl_FragColor=vec4(.004,.010,.008,vF*exp(-q*4.2)*smoothstep(1.,.7,q));}',
  });
  m.toneMapped = false;
  const M = new T.InstancedMesh(g, m, n);
  M.count = 0;
  M.frustumCulled = false;
  M.renderOrder = -2;
  M.position.y = 0.004;
  return M;
}
export class Rond {
  constructor(n = 20) {
    this.n = n;
    this.g = new T.Group();
    this.L = [];
    this.t = 0;
    this.o = ombres(n * 3 + 1);
    this.b = ballon(0.11, { n: 24, m: 16 });
    this.b.rotation.set(0.5, 0.35, 0.2);
    this.g.add(herbe(), this.o, this.b);
    this.qui = Math.floor(n / 2);
    this.mt = new T.Matrix4();
    this.v = new T.Vector3();
    this.q = new T.Quaternion();
    this.e = new T.Vector3();
  }
  /* la place i : 0 est la plus proche de l'œil, on tourne vers la droite */
  ajoute(f, i) {
    this.retire(i);
    const a = (i / this.n) * PI2,
      j = {
        f,
        i,
        a,
        S: new Squelette(f),
        r: i * 1.7 + 0.3,
        c: i % 2 ? 1 : -1,
        clin: al(1, 5),
        tour: 0,
        neuf: 1,
        re: [0, 0],
        va: [0, 0],
        ph: i * 0.37,
        po: HANCHES.includes(i) ? 'hanches' : 'ballon',
      };
    f.g.position.set(Math.sin(a) * RAYON, 0, Math.cos(a) * RAYON);
    f.g.rotation.y = a + Math.PI;
    this.g.add(f.g);
    this.L[i] = j;
    return j;
  }
  retire(i) {
    const j = this.L[i];
    if (!j) return null;
    this.g.remove(j.f.g);
    this.L[i] = null;
    return j.f;
  }
  /* dt : secondes écoulées ; vit : faux si la personne a demandé moins de mouvement */
  avance(dt, vit = true) {
    if (vit) this.t += dt;
    const t = this.t,
      o = this.o,
      k = dt ? 1 - Math.exp(-dt * 4.5) : 1,
      B = this.L[this.qui];
    let n = 0;
    const tache = (x, z, rx, rz, f, an) => {
      this.q.setFromAxisAngle(this.v.set(0, 1, 0), an);
      this.mt.compose(this.v.set(x, 0, z), this.q, this.e.set(rx, 1, rz));
      o.setMatrixAt(n, this.mt);
      o.geometry.attributes.aF.array[n] = f;
      n++;
    };
    for (const j of this.L) {
      if (!j) continue;
      const { f, S, a } = j,
        ba = j === B;
      /* il regarde le ballon, et de temps en temps un autre joueur */ if (t > j.tour || j.neuf) {
        const autre = Math.random() < (ba ? 1 : 0.38),
          b = autre ? al(0.62, 1.38) * Math.PI + a : (this.qui / this.n) * PI2,
          x = Math.sin(b) * RAYON - Math.sin(a) * RAYON,
          z = Math.cos(b) * RAYON - Math.cos(a) * RAYON,
          y = Math.atan2(x, z) - (a + Math.PI),
          w = Math.atan2(Math.sin(y), Math.cos(y));
        j.va = ba && !autre ? [0, 0.35] : [borne(w, -0.75, 0.75) * 0.85, autre ? 0.02 : 0.16];
        j.tour = t + al(1.6, 4.8);
      }
      for (const c of [0, 1]) j.re[c] += (j.va[c] - j.re[c]) * (j.neuf ? 1 : k);
      j.neuf = 0;
      const p = poseVie(S, {
        genre: ba ? 'dessus' : j.po || 'ballon',
        c: j.c,
        t: t * (0.92 + (0.16 * ((j.i * 7) % 5)) / 4),
        r: j.r,
        regard: j.re,
        tete: [0, 0, 0],
      });
      if (t > j.clin + 0.13) j.clin = t + al(2, 5.5);
      f.u.uClin.value = vit && t > j.clin ? 1 : 0;
      const s = f.g.scale.x,
        ca = Math.cos(a + Math.PI),
        sa = Math.sin(a + Math.PI),
        X = f.g.position.x,
        Z = f.g.position.z,
        W = (x, z) => [X + (x * ca + z * sa) * s, Z + (-x * sa + z * ca) * s];
      tache(...W(0, 0.04), 0.86, 0.66, 0.6, a);
      p.pieds.forEach((q, z) => {
        if (q) tache(...W(q.x, q.z + 0.02), 0.17, 0.3, 0.72, a + Math.PI + 0.25 * Math.sign(q.x));
      });
      if (ba) {
        const q = W(p.ballon.x, p.ballon.z);
        this.b.position.set(q[0], p.ballon.y * s, q[1]);
        this.b.scale.setScalar(1);
        this.bal = q;
      }
    }
    this.b.visible = !!B;
    if (B) tache(this.bal[0], this.bal[1], 0.21, 0.21, 0.8, 0);
    o.count = n;
    o.instanceMatrix.needsUpdate = true;
    o.geometry.attributes.aF.needsUpdate = true;
  }
  fini() {
    for (let i = 0; i < this.n; i++) {
      const f = this.retire(i);
      if (f) f.fini();
    }
  }
}
/* place l'appareil photo pour que tout le rond tienne dans l'image, quel que soit son format. marge : part laissée libre */
export function cadreRond(cam, W, H, el = 36, o = {}) {
  const e = (el * Math.PI) / 180,
    s = Math.sin(e),
    c = Math.cos(e),
    tv = Math.tan((cam.fov * Math.PI) / 360) * (1 - (o.marge ?? 0.04)),
    th = (tv * W) / H,
    P = [];
  for (let i = 0; i < 24; i++) {
    const a = (i / 24) * PI2,
      x = Math.sin(a),
      z = Math.cos(a);
    for (const [r, y] of [
      [RAYON + 0.42, 0],
      [RAYON + 0.3, 1.86],
    ])
      P.push([x * r, y * c - z * r * s, y * s + z * r * c]);
  } /* repère de l'appareil : droite, haut, vers lui */
  let m = 0,
    d = 1;
  for (let k = 0; k < 30; k++) {
    d = 0;
    let a = 1e9,
      b = -1e9;
    for (const [x, y, z] of P) d = Math.max(d, z + Math.abs(x) / th, z + Math.abs(y - m) / tv);
    for (const [x, y, z] of P) {
      const q = (y - m) / (d - z);
      a = Math.min(a, q);
      b = Math.max(b, q);
    }
    m += ((a + b) / 2) * d * 0.7;
  }
  cam.aspect = W / H;
  cam.near = Math.max(0.1, d - 9);
  cam.far = d + 12;
  const hy = m * c,
    hz = -m * s;
  cam.position.set(0, hy + d * s, hz + d * c);
  cam.lookAt(0, hy, hz);
  cam.updateProjectionMatrix();
  cam.updateMatrixWorld();
  return d;
}
