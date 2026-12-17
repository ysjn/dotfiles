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

local function is_rex_server_process()
  local function non_empty(name)
    local value = os.getenv(name)
    return type(value) == "string" and value ~= ""
  end
  return non_empty("REX_SERVER_START_LOCK_HELD")
    or non_empty("REX_SERVER_LOG_PATH")
    or non_empty("REX_SERVER_READY_PATH")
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
