import { foldLine } from "./fold.ts";

function assert(condition: boolean, message: string): void {
  if (!condition) throw new Error(message);
}

const encoder = new TextEncoder();

function lines(folded: string): string[] {
  return folded.split("\r\n").slice(0, -1);
}

function unfold(folded: string): string {
  return lines(folded).map((line, i) => (i === 0 ? line : line.slice(1))).join(
    "",
  );
}

Deno.test("une ligne courte reste telle quelle", () => {
  assert(foldLine("SUMMARY:Match") === "SUMMARY:Match\r\n", "ligne courte");
});

Deno.test("aucune ligne ne dépasse 75 octets, accents et emoji compris", () => {
  const text = `DESCRIPTION:${"Été — rendez-vous à l'entraînement ⚽ ".repeat(8)}`;
  const folded = foldLine(text);
  for (const line of lines(folded)) {
    const octets = encoder.encode(line).length;
    assert(octets <= 75, `ligne de ${octets} octets`);
  }
  assert(lines(folded).length > 1, "doit être coupée");
});

Deno.test("la coupe ne casse aucun caractère et se recolle à l'identique", () => {
  const text = `SUMMARY:${"é—⚽😀".repeat(40)}`;
  const folded = foldLine(text);
  assert(unfold(folded) === text, "texte recollé différent");
  assert(!folded.includes("�"), "caractère coupé en deux");
  for (const line of lines(folded).slice(1)) {
    assert(line.startsWith(" "), "la suite doit commencer par une espace");
  }
});
