/* La peau de la tête, déroulée comme une étiquette : d'un point de la tête à sa place dans l'image du visage. Sert à peindre l'image et à la poser. */
export const DEROULE = [0.02, 0.7, -0.272, 0.476]; /* axe, part serrée devant, bas, hauteur */
const DER = DEROULE;
export function deroule(x, y, z, s = 0) {
  let a = Math.atan2(x, z + DER[0]);
  if (s && a * s < 0 && z < -0.05) a += s * 2 * Math.PI;
  const g = a < 0 ? -1 : 1,
    t = Math.abs(a) / Math.PI,
    f = (q) => (q > 1 ? 2 - f(2 - q) : DER[1] * (1 - (1 - q) * (1 - q)) + (1 - DER[1]) * q);
  return [0.5 + 0.5 * g * f(t), (y - DER[2]) / DER[3]];
}
