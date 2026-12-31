import * as T from 'three';
/* ombre au sol : une tache douce par pied, une par ballon, une large pour le corps. Pas d'éclairage, donc rien à calculer pour le téléphone. */
export function sol(o = {}) {
  const n = o.n || 6,
    A = [];
  for (let i = 0; i < n; i++) A.push(new T.Vector4(0, 0, 1, 0));
  const B = A.map(() => new T.Vector2(1, 0));
  const g = new T.PlaneGeometry(o.l || 3.2, o.p || 2.4);
  g.rotateX(-Math.PI / 2);
  const m = new T.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    uniforms: {
      uA: { value: A },
      uB: { value: B },
      uC: { value: new T.Color(o.c || '#050a12') },
      uL: { value: new T.Color(o.lueur || '#33526c') },
      uF: { value: o.force ?? 0 },
    },
    vertexShader:
      'varying vec2 vP;void main(){vP=position.xz;gl_Position=projectionMatrix*viewMatrix*modelMatrix*vec4(position,1.);}',
    fragmentShader: `varying vec2 vP;uniform vec4 uA[${n}];uniform vec2 uB[${n}];uniform vec3 uC,uL;uniform float uF;void main(){float r=1.;for(int i=0;i<${n};i++){vec2 d=vP-uA[i].xy;float c=cos(uB[i].y),s=sin(uB[i].y);d=vec2(c*d.x-s*d.y,s*d.x+c*d.y);d.x*=uB[i].x;float q=dot(d,d)/(uA[i].z*uA[i].z);r*=1.-uA[i].w*exp(-q*1.6);}{float g=dot(vP,vP);float l=uF*exp(-g*1.9)*(1.-smoothstep(.9,1.44,g));float a=1.-r*(1.-l);gl_FragColor=vec4(mix(uC,uL,a>0.?r*l/a:0.),a);}
  #include <colorspace_fragment>
  }`,
  });
  m.toneMapped = false;
  const M = new T.Mesh(g, m);
  M.renderOrder = -1;
  M.position.y = 0.001;
  /* i, x, z, rayon, force, allongement (1/x), angle */ M.tache = (i, x, z, r, f, al = 1, an = 0) => {
    A[i].set(x, z, r, f);
    B[i].set(al, an);
  };
  return M;
}

/* l'herbe, la nuit : éclairée autour de lui, tondue en bandes, et qui se perd dans le noir. Les ombres se posent dessus, dans le même dessin */
export function gazon(o = {}) {
  const n = 4,
    A = Array.from({ length: n }, () => new T.Vector4(0, 0, 1, 0)),
    B = A.map(() => new T.Vector2(1, 0)),
    g = new T.PlaneGeometry(26, 26);
  g.rotateX(-Math.PI / 2);
  const m = new T.ShaderMaterial({
    transparent: true,
    depthWrite: false,
    uniforms: {
      uA: { value: A },
      uB: { value: B },
      uH: { value: new T.Color(o.herbe || '#2b7f3f') },
      uO: { value: new T.Color('#04120a') },
    },
    vertexShader:
      'varying vec2 vP;void main(){vP=position.xz;gl_Position=projectionMatrix*viewMatrix*modelMatrix*vec4(position,1.);}',
    fragmentShader: `varying vec2 vP;uniform vec4 uA[${n}];uniform vec2 uB[${n}];uniform vec3 uH,uO;
  float ha(vec2 p){p=fract(p*vec2(.1031,.1030));p+=dot(p,p.yx+33.33);return fract((p.x+p.y)*p.x);}
  float no(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(ha(i),ha(i+vec2(1,0)),f.x),mix(ha(i+vec2(0,1)),ha(i+vec2(1,1)),f.x),f.y);}
  void main(){
    float px=max(length(dFdx(vP)),length(dFdy(vP)));
    /* les bandes de la tondeuse */
    float b=smoothstep(-px-.02,px+.02,abs(fract(vP.x/2.2+.25)-.5)*2.2-.55);
    vec3 c=uH*mix(.86,1.10,b);
    /* les brins : un grain fin, qui s'efface avec la distance */
    float f=1.-smoothstep(.004,.030,px);
    c*=1.+f*.34*(no(vP*vec2(95.,60.))-.5)+.13*(no(vP*vec2(9.,7.))-.5);
    float r=1.;for(int i=0;i<${n};i++){vec2 d=vP-uA[i].xy;float k=cos(uB[i].y),s=sin(uB[i].y);d=vec2(k*d.x-s*d.y,s*d.x+k*d.y);d.x*=uB[i].x;r*=1.-uA[i].w*exp(-dot(d,d)/(uA[i].z*uA[i].z)*1.6);}
    float q=length(vP);
    c=mix(uO,c,r*mix(1.,.55,smoothstep(1.,5.,q)));
    gl_FragColor=vec4(c,1.-smoothstep(2.6,9.5,q));
  #include <colorspace_fragment>
  }`,
  });
  m.toneMapped = false;
  const M = new T.Mesh(g, m);
  M.renderOrder = -1;
  M.visible = false;
  M.tache = (i, x, z, r, f, al = 1, an = 0) => {
    A[i].set(x, z, r, f);
    B[i].set(al, an);
  };
  return M;
}
