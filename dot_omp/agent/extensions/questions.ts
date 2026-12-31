import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";
import { UiNode } from "@oh-my-pi/pi-tui/node";
import { defineRolePainter, painterFor, rolePainterRegistrations, type Painter } from "@oh-my-pi/pi-tui/term/paint";

const role = "omp.ask.card";

// Keep omp's layout, scroll position, mouse targets and caret. Only repaint the outer frame.
function questionFrame(paint: Painter): Painter {
  return (node, cx) => {
    const block = paint(node, cx);
    const { rows } = block;
    if (rows.length < 3) return block; // Hidden or height-constrained ask.

    const { theme } = cx;
    const box = theme.symbols.box;
    const header = Bun.stripANSI(rows[0]);
    if (!header.startsWith(box.topLeft + box.horizontal) || !header.endsWith(box.topRight)) return block;

    const label = header.slice(box.topLeft.length + box.horizontal.length, -box.topRight.length);
    let end = label.length;
    while (end && label.endsWith(box.horizontal, end)) end -= box.horizontal.length;
    const title = label.slice(0, end).padEnd(label.length);
    const edge = theme.fg("border", box.vertical);
    const rail = theme.fg("warning", box.vertical);
    const framed = rows.map((row, i) => {
      if (i === 0) return theme.style("strong inverse warning", ` ?${title} `);
      if (i === rows.length - 1) return theme.fg("warning", Bun.stripANSI(row));
      if (!row.startsWith(edge) || !row.endsWith(edge)) return row;
      return rail + row.slice(edge.length, -edge.length) + rail;
    });
    return { ...block, rows: framed };
  };
}

export default function questions(pi: ExtensionAPI) {
  let restore: (() => void) | undefined;
  pi.on("session_start", (_event, ctx) => {
    if (ctx.mode !== "tui" || restore || !rolePainterRegistrations().has(`col|${role}`)) return;
    const card = new UiNode("col", { role });
    const original = painterFor(card)!;
    const framed = questionFrame(original);
    defineRolePainter("col", role, framed);
    restore = () => {
      if (painterFor(card) === framed) defineRolePainter("col", role, original);
      restore = undefined;
    };
  });
  pi.on("session_shutdown", () => restore?.());
}
