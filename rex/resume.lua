-- Pre-start OpenCode's shared background service once before Rex restores
-- saved panes. Without this, multiple resumed `opencode --session ...` panes
-- race in `service.ensure` and fail on the managed service port.
local function is_callable(value)
  if type(value) == "function" then
    return true
  end
  if type(value) == "table" then
    local mt = getmetatable(value)
    return type(mt) == "table" and type(mt.__call) == "function"
  end
  return false
end

local function is_rex_server_command(args)
  if type(args) ~= "string" then
    return false
  end
  local trimmed = args:gsub("^%s+", ""):gsub("%s+$", "")
  if trimmed == "" then
    return false
  end
  local rest = trimmed:match("^rex%s+(.+)$") or trimmed:match("^.-/rex%s+(.+)$")
  if not rest then
    return false
  end
  local expect_flag_value = false
  local saw_server = false
  for token in rest:gmatch("%S+") do
    if expect_flag_value then
      expect_flag_value = false
    elseif saw_server then
      return token == "run"
    elseif token == "server" then
      saw_server = true
    elseif token == "-S" or token == "--server"
      or token == "-C" or token == "--client"
      or token == "--timeout" or token == "--color" then
      expect_flag_value = true
    elseif token:sub(1, 1) == "-" then
      -- Ignore other global flags such as -v, --verbose, or --flag=value.
    else
      return false
    end
  end
  return false
end

local function is_rex_server_process()
  -- `rex server run` unsets its internal startup env vars (REX_SERVER_START_LOCK_HELD,
  -- REX_SERVER_LOG_PATH, REX_SERVER_READY_PATH) before loading init.lua, so inspect
  -- the parent process command line directly instead.
  local res = rex.exec({ "/bin/sh", "-c", 'exec /bin/ps -p "$PPID" -o args=' }, {
    timeout = 2,
    stderr = false,
  })
  if not (res and res.ok and type(res.stdout) == "string") then
    return false
  end
  return is_rex_server_command(res.stdout)
end

local function read_opencode_service_pid()
  local state_home = os.getenv("XDG_STATE_HOME")
  if type(state_home) ~= "string" or state_home == "" then
    local home = os.getenv("HOME")
    if type(home) ~= "string" or home == "" then
      return nil
    end
    state_home = home .. "/.local/state"
  end
  local file = io.open(state_home .. "/opencode/service.json", "r")
  if not file then
    return nil
  end
  local content = file:read("*a")
  file:close()
  if type(content) ~= "string" or content == "" then
    return nil
  end
  if rex and rex.json and is_callable(rex.json.decode) then
    local ok, decoded = pcall(rex.json.decode, content)
    if ok and type(decoded) == "table" and type(decoded.pid) == "number" then
      local pid = decoded.pid
      if pid > 0 and pid == math.floor(pid) then
        return pid
      end
    end
  end
  local matched = content:match('"pid"%s*:%s*(%d+)')
  local pid = matched and tonumber(matched) or nil
  if pid and pid > 0 and pid == math.floor(pid) then
    return pid
  end
  return nil
end

local function is_opencode_service_running()
  local pid = read_opencode_service_pid()
  if not pid then
    return false
  end
  local res = rex.exec({ "/bin/ps", "-p", tostring(pid), "-o", "comm=" }, {
    timeout = 2,
    stderr = false,
  })
  if not (res and res.ok and type(res.stdout) == "string") then
    return false
  end
  local comm = res.stdout:match("([^/%s]+)%s*$")
  return comm == "opencode" or comm == ".opencode"
end

local function ensure_opencode_service()
  if not (rex and is_callable(rex.exec)) then
    return
  end
  if not is_rex_server_process() then
    return
  end
  if is_opencode_service_running() then
    return
  end
  rex.exec({ "/bin/zsh", "-lc", "opencode service start" }, {
    timeout = 6,
    stdout = false,
    stderr = false,
  })
end

pcall(ensure_opencode_service)

-- Temporary Program Resume (OSC 7577) trust rule for Antigravity CLI (agy).
-- Paired with ~/.gemini/config/hooks/osc7577-resume.ts until agy supports
-- OSC 7577 natively (google-antigravity/antigravity-cli#1939) and Rex ships a
-- built-in rule.
rex.set("resume.trust.agy", {
  command = { { "agy", "antigravity" }, "--conversation", rex.match.uuid },
})

-- Match interactive agy sessions launched through the local GenAI Gateway wrapper
-- (~/.local/bin/agy-gateway -> node .../gemini-double-check/scripts/gateway.ts).
rex.set("resume.trust.agy-gateway", {
  command = {
    "node",
    os.getenv("HOME") .. "/.codex/skills/gemini-double-check/scripts/gateway.ts",
    "--conversation",
    rex.match.uuid,
  },
})
