-- Menu of `just` recipes for the focused pane's directory (the tmux just-menu.sh in Rex).
--
-- Recipes come from `just --dump`, so private ones are hidden and module recipes
-- show as `foo::recipe`. A recipe that takes parameters asks for them first. The
-- command is typed into a new shell below the pane, so the output stays around.

-- Rex may start without the shell's PATH.
local function just_path()
  local home = os.getenv("HOME") or ""
  return table.concat({
    "/opt/homebrew/bin",
    home .. "/.local/share/mise/shims",
    os.getenv("PATH") or "/usr/bin:/bin",
  }, ":")
end

local function signature(recipe)
  local parts = {}
  for _, p in ipairs(recipe.parameters or {}) do
    local prefix = (p.kind == "plus" and "+") or (p.kind == "star" and "*") or ""
    local default = ""
    if type(p.default) == "string" then
      default = '="' .. p.default .. '"'
    elseif p.default ~= nil then
      default = "=…"
    end
    parts[#parts + 1] = prefix .. p.name .. default
  end
  return table.concat(parts, " ")
end

local function sorted_keys(map)
  local keys = {}
  for key in pairs(map or {}) do
    keys[#keys + 1] = key
  end
  table.sort(keys)
  return keys
end

-- Top-level recipes first, then each module's, both in name order.
local function collect(justfile, prefix, items)
  for _, name in ipairs(sorted_keys(justfile.recipes)) do
    local recipe = justfile.recipes[name]
    if not recipe.private then
      items[#items + 1] = {
        id = prefix .. name,
        subtitle = type(recipe.doc) == "string" and recipe.doc or nil,
        detail = signature(recipe),
        icon = "terminal",
      }
    end
  end
  for _, name in ipairs(sorted_keys(justfile.modules)) do
    collect(justfile.modules[name], prefix .. name .. "::", items)
  end
  return items
end

rex.action{
  name = "just_menu",
  title = "Run Just Recipe…",
  -- Both are asked for when missing.
  args = { recipe = "string?", params = "string?" },
  run = function(ctx, args)
    local process, err = rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    })
    if not process then error(err, 0) end
    local cwd = (process.foreground and process.foreground.cwd)
      or (process.child and process.child.cwd)
    if not cwd then error("Cannot determine the focused pane's directory", 0) end

    local dump, err = rex.exec({ "just", "--dump", "--dump-format", "json" }, {
      cwd = cwd,
      env = { PATH = just_path() },
      timeout = 10,
    })
    if not dump then error(err, 0) end
    if not dump.ok then
      error("No usable justfile here: " .. dump.stderr, 0)
    end
    local justfile, err = rex.json.decode(dump.stdout)
    if not justfile then error(err, 0) end
    local items = collect(justfile, "", {})
    if #items == 0 then error("The justfile has no recipes", 0) end

    local recipe = args.recipe
      or rex.ui.pick{ title = "just", placeholder = "Filter recipes", items = items }
    if not recipe then return end
    local chosen
    for _, item in ipairs(items) do
      if item.id == recipe then chosen = item end
    end
    if not chosen then error("No recipe named " .. recipe, 0) end

    local params = args.params
    if not params and chosen.detail ~= "" then
      params = rex.ui.input{
        title = "just " .. recipe .. " " .. chosen.detail,
        placeholder = chosen.detail,
        confirm = "Run",
      }
      if not params then return end
    end
    local command = "just " .. recipe
    if params and params ~= "" then command = command .. " " .. params end

    local split, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = "vertical",
      side = "after",
      ratio = 0.7, -- the share kept by the pane above
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { cwd = cwd },
      },
    }
    if not split then error(err, 0) end
    local _, err = rex.block.call("com.superlogical.terminal", "write", {
      block_id = split.block_ids[1],
      data = command .. "\r",
    })
    if err then error(err, 0) end
    return { block_id = split.block_ids[1] }
  end,
}
