/* Le visage d'un joueur en image fixe, sans fond : la ligne « Mon avatar » du profil.
   L'image faite, tout est rendu à l'appareil : elle ne change que si l'avatar change. */
import * as T from 'three';
import { Squelette, poseVie } from './poses.js';

/* ce qu'on voit, à la hauteur de la tête : un peu d'épaules, la coiffure entière */
const BAS = 1.32,
  AIR = 0.03,
  FOV = 9,
  /* il regarde un peu de côté */ AZ = -0.3,
  EL = 0.05;

/* joueur : fait venir le joueur habillé (figurine.js) ; px : le côté de l'image. Rend un PNG, en octets, ou rien si l'appareil refuse la 3D */
export async function portrait(joueur, px) {
  /* dessinée en deux fois plus grand, puis réduite : les cheveux restent nets */
  const grand = 2 * px,
    toile = Object.assign(document.createElement('canvas'), { width: grand, height: grand }),
    context = toile.getContext('webgl2', { alpha: true, antialias: true });
  if (!context) return null;
  const gl = new T.WebGLRenderer({ canvas: toile, context });
  let f;
  try {
    f = await joueur();
    gl.setClearColor(0, 0);
    gl.toneMapping = T.NoToneMapping;
    gl.setSize(grand, grand, false);
    const sc = new T.Scene(),
      S = new Squelette(f);
    sc.add(f.g);
    poseVie(S, { c: 1, t: 0.4, r: 0, regard: [0, 0] });
    S.pose();
    f.g.scale.setScalar(1);
    f.g.rotation.y = AZ;
    sc.updateMatrixWorld(true);
    const { haut, x } = coiffure(f),
      h = haut + AIR - BAS,
      y = BAS + h / 2,
      d = h / 2 / Math.tan((FOV * Math.PI) / 360),
      cam = new T.PerspectiveCamera(FOV, 1, 0.1, 80);
    cam.position.set(x, y + Math.sin(EL) * d, Math.cos(EL) * d);
    cam.lookAt(x, y, 0);
    cam.updateMatrixWorld(true);
    gl.render(sc, cam);
    const petite = Object.assign(document.createElement('canvas'), { width: px, height: px }),
      c = petite.getContext('2d');
    c.imageSmoothingQuality = 'high';
    c.drawImage(toile, 0, 0, px, px);
    const png = await new Promise((ok) => petite.toBlob(ok, 'image/png'));
    return new Uint8Array(await png.arrayBuffer());
  } finally {
    f?.fini();
    gl.dispose();
    gl.forceContextLoss();
  }
}
/* le point le plus haut de sa tête, cheveux compris, et le milieu de son visage. La tête et les cheveux ont le même repère : celui de f.gt */
function coiffure(f) {
  const p = new T.Vector3(),
    M = f.gt.matrixWorld,
    T0 = f.T0.clone().add(f.repos.tete),
    P = f.corps.geometry.attributes.position,
    C = f.poils?.geometry.attributes.position;
  let haut = -Infinity;
  for (let i = 0; i < P.count; i++)
    if (P.getY(i) > T0.y) haut = Math.max(haut, p.fromBufferAttribute(P, i).sub(T0).applyMatrix4(M).y);
  for (let i = 0; i < (C?.count || 0); i++) haut = Math.max(haut, p.fromBufferAttribute(C, i).applyMatrix4(M).y);
  return { haut, x: p.set(0, 0, 0).applyMatrix4(M).x };
}
