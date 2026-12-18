-- Run with: luajit rex/tests/opencode-service-prestart.lua
local root = assert(debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])"))

local function run_case(opts)
	local env_map = opts.env or {}
	local files = opts.files or {}
	local exec_calls = {}
	local set_calls = {}

	local exec_impl = function(argv, exec_opts)
		exec_calls[#exec_calls + 1] = { argv = argv, opts = exec_opts }
		if opts.on_exec then
			return opts.on_exec(argv, exec_opts)
		end
		return { ok = true, code = 0, stdout = "", stderr = "" }
	end

	local exec_obj = exec_impl
	if opts.exec_as_callable_table ~= false then
		exec_obj = setmetatable({}, {
			__call = function(_, argv, exec_opts)
				return exec_impl(argv, exec_opts)
			end,
		})
	end

	local custom_os = setmetatable({
		getenv = function(name)
			return env_map[name]
		end,
	}, { __index = os })

	local custom_io = setmetatable({
		open = function(path, mode)
			local content = files[path]
			if content == nil then
				return nil, "no such file"
			end
			return {
				read = function(_, fmt)
					assert(fmt == "*a")
					return content
				end,
				close = function() end,
			}
		end,
	}, { __index = io })

	local chunk = assert(loadfile(root .. "../resume.lua"))
	setfenv(chunk, setmetatable({
		os = custom_os,
		io = custom_io,
		rex = {
			exec = exec_obj,
			json = opts.json,
			match = { uuid = "<uuid>" },
			set = function(key, value)
				set_calls[key] = value
			end,
		},
	}, { __index = _G }))
	chunk()

	return exec_calls, set_calls
end

local REX_SERVER_CMD =
	"/Users/test/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex server run --listen unix:///tmp/server.sock\n"

local function is_parent_cmd_probe(argv)
	return argv[1] == "/bin/sh" and argv[2] == "-c" and argv[3] == 'exec /bin/ps -p "$PPID" -o args='
end

-- 1. Skips pre-start outside `rex server run` (e.g. `rex config check`, `rex server status`).
for _, non_server_cmd in ipairs({
	"/Users/test/.local/bin/rex config check\n",
	'/Users/test/.local/bin/rex config check --config "/tmp/server run/init.lua"\n',
	"/Users/test/.local/bin/rex server status\n",
	"/usr/bin/other-tool server run\n",
}) do
	local calls, rules = run_case({
		env = { HOME = "/Users/test" },
		on_exec = function(argv)
			assert(is_parent_cmd_probe(argv), "Expected only parent process probe outside rex server run")
			return { ok = true, code = 0, stdout = non_server_cmd }
		end,
	})
	assert(#calls == 1, "Expected only parent process probe for: " .. non_server_cmd)
	assert(rules["resume.trust.agy"] ~= nil and rules["resume.trust.agy-gateway"] ~= nil)
end

-- 2. Starts service when `rex server run` starts without REX_SERVER_* env vars and service.json is absent.
do
	local calls, rules = run_case({
		env = { HOME = "/Users/test" },
		on_exec = function(argv)
			if is_parent_cmd_probe(argv) then
				return { ok = true, code = 0, stdout = REX_SERVER_CMD }
			end
			return { ok = true, code = 0, stdout = "" }
		end,
	})
	assert(#calls == 2, "Expected parent probe followed by opencode service start")
	assert(is_parent_cmd_probe(calls[1].argv))
	assert(calls[2].argv[1] == "/bin/zsh")
	assert(calls[2].argv[2] == "-lc")
	assert(calls[2].argv[3] == "opencode service start")
	assert(calls[2].opts.timeout == 6)
	assert(calls[2].opts.stdout == false and calls[2].opts.stderr == false)
	assert(rules["resume.trust.agy"] ~= nil and rules["resume.trust.agy-gateway"] ~= nil)
end

-- 3. Recognizes `rex server run` even with leading global flags.
do
	local calls = run_case({
		env = { HOME = "/Users/test" },
		on_exec = function(argv)
			if is_parent_cmd_probe(argv) then
				return { ok = true, code = 0, stdout = "/opt/homebrew/bin/rex -v --timeout 15s server run --restore=true\n" }
			end
			return { ok = true, code = 0, stdout = "" }
		end,
	})
	assert(#calls == 2, "Expected service start with leading global flags")
	assert(calls[2].argv[1] == "/bin/zsh" and calls[2].argv[3] == "opencode service start")
end

-- 4. Skips start when service.json points to a live opencode process.
do
	local calls = run_case({
		env = { HOME = "/Users/test" },
		files = {
			["/Users/test/.local/state/opencode/service.json"] = '{"pid":54904,"url":"http://127.0.0.1:49374"}',
		},
		on_exec = function(argv)
			if is_parent_cmd_probe(argv) then
				return { ok = true, code = 0, stdout = REX_SERVER_CMD }
			end
			assert(argv[1] == "/bin/ps" and argv[3] == "54904")
			return { ok = true, code = 0, stdout = "/opt/homebrew/Cellar/opencode-v2/2.5.1/bin/opencode\n" }
		end,
	})
	assert(#calls == 2, "Expected parent probe and ps liveness check only when already running")
end

-- 5. Starts service when service.json PID is stale or belongs to another process.
do
	local calls = run_case({
		env = {
			HOME = "/Users/test",
			XDG_STATE_HOME = "/Users/test/xdg-state",
		},
		files = {
			["/Users/test/xdg-state/opencode/service.json"] = '{"pid":12345}',
		},
		on_exec = function(argv)
			if is_parent_cmd_probe(argv) then
				return { ok = true, code = 0, stdout = REX_SERVER_CMD }
			end
			if argv[1] == "/bin/ps" then
				return { ok = true, code = 0, stdout = "/usr/bin/python3\n" }
			end
			return { ok = true, code = 0, stdout = "" }
		end,
	})
	assert(#calls == 3, "Expected parent probe, ps check, and opencode service start")
	assert(calls[2].argv[1] == "/bin/ps" and calls[2].argv[3] == "12345")
	assert(calls[3].argv[1] == "/bin/zsh" and calls[3].argv[3] == "opencode service start")
end

-- 6. Uses rex.json.decode when provided and still works with function rex.exec.
do
	local decoded_called = false
	local calls = run_case({
		exec_as_callable_table = false,
		env = { HOME = "/Users/test" },
		files = {
			["/Users/test/.local/state/opencode/service.json"] = '{"pid":4242}',
		},
		json = {
			decode = function()
				decoded_called = true
				return { pid = 4242 }
			end,
		},
		on_exec = function(argv)
			if is_parent_cmd_probe(argv) then
				return { ok = true, code = 0, stdout = REX_SERVER_CMD }
			end
			assert(argv[1] == "/bin/ps" and argv[3] == "4242")
			return { ok = true, code = 0, stdout = ".opencode\n" }
		end,
	})
	assert(decoded_called, "Expected rex.json.decode to be used")
	assert(#calls == 2)
end

-- 7. Never aborts resume.lua load if rex.exec throws an error.
do
	local calls, rules = run_case({
		env = { HOME = "/Users/test" },
		on_exec = function()
			error("exec boom")
		end,
	})
	assert(#calls == 1)
	assert(rules["resume.trust.agy"] ~= nil and rules["resume.trust.agy-gateway"] ~= nil)
end

print("PASS: opencode service pre-start skips check mode, respects live PID, starts when missing/stale, and fails safely")
