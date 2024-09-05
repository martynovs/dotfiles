import { existsSync, mkdirSync, readdirSync, readFileSync, renameSync, rmSync, unlinkSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, join } from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

// pstack skills whose names collide with other skills, and the names to load them under.
// pi has no rename setting, so each one is synced from the pstack clone into a cache folder
// with a new `name:` and offered as an extra skill path. Nothing from pstack is kept in this repo.
const renames: Record<string, string> = { tdd: "pstack-tdd", teach: "pstack-teach" };

// Several pi instances share the cache and read it while another one starts, so the sync never
// removes a folder that is in use: a file is rewritten only when its content changed, and a
// rewrite goes through a temp file and an atomic rename, so a reader sees the old or the new file.
function files(dir: string, prefix = ""): string[] {
  if (!existsSync(dir)) return [];
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) =>
    entry.isDirectory() ? files(join(dir, entry.name), `${prefix}${entry.name}/`) : [`${prefix}${entry.name}`],
  );
}

function writeIfChanged(file: string, data: Buffer) {
  try {
    if (readFileSync(file).equals(data)) return;
  } catch {}
  mkdirSync(dirname(file), { recursive: true });
  const temp = `${file}.${process.pid}.tmp`;
  writeFileSync(temp, data);
  renameSync(temp, file);
}

function syncSkill(from: string, to: string, name: string) {
  const wanted = files(from);
  // Read everything first. The source can be mid-update (a git pull rewrites files in place), so a
  // SKILL.md without frontmatter is skipped and the existing copy stays until the next sync.
  const data = new Map<string, Buffer>();
  for (const file of wanted) data.set(file, readFileSync(join(from, file)));
  const text = data.get("SKILL.md")?.toString("utf8") ?? "";
  if (!text.startsWith("---") || !/^name:/m.test(text)) return;
  data.set("SKILL.md", Buffer.from(text.replace(/^name:.*$/m, `name: ${name}`)));
  for (const [file, content] of data) writeIfChanged(join(to, file), content);
  // Only files the skill no longer has are removed; temp files belong to another instance's write.
  for (const file of files(to)) if (!wanted.includes(file) && !file.endsWith(".tmp")) unlinkSync(join(to, file));
}

export default function (pi: ExtensionAPI) {
  pi.on("resources_discover", () => {
    const agent = process.env.PI_CODING_AGENT_DIR ?? join(homedir(), ".pi", "agent");
    const source = join(agent, "git", "github.com", "cursor", "plugins", "harness", "pstack", "claude-code", "skills");
    const cache = join(agent, "cache", "pstack-renamed");

    const skillPaths: string[] = [];
    try {
      mkdirSync(cache, { recursive: true });
      for (const [from, to] of Object.entries(renames)) {
        // The clone does not exist until pi has installed the package; an existing copy is kept until then.
        try {
          if (existsSync(join(source, from, "SKILL.md"))) syncSkill(join(source, from), join(cache, to), to);
        } catch {
          // A file vanished mid-update; the copy from the last good sync stays.
        }
        if (existsSync(join(cache, to, "SKILL.md"))) skillPaths.push(join(cache, to));
      }
      // Copies of renames that were removed from the list above are not used by anything.
      for (const entry of readdirSync(cache)) {
        if (!Object.values(renames).includes(entry)) rmSync(join(cache, entry), { recursive: true, force: true });
      }
    } catch {
      // Never block startup; the next reload tries again.
    }
    return { skillPaths };
  });
}
