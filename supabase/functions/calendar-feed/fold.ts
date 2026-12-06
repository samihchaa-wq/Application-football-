// Découpe d'une ligne iCalendar (RFC 5545 §3.1) : 75 octets au plus par ligne,
// la suite commence par une espace. On compte des octets UTF-8, pas des
// caractères, et on ne coupe jamais au milieu d'un caractère (accent, « — »,
// emoji) : sinon l'agenda lit un texte abîmé.
const MAX_OCTETS = 75;
const encoder = new TextEncoder();

export function foldLine(value: string): string {
  let result = "";
  let line = "";
  let used = 0;
  let limit = MAX_OCTETS;
  for (const char of value) {
    const size = encoder.encode(char).length;
    if (used + size > limit) {
      result += `${line}\r\n`;
      line = " ";
      used = 1;
      limit = MAX_OCTETS;
    }
    line += char;
    used += size;
  }
  return `${result}${line}\r\n`;
}
