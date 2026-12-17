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

-- 1. Skips pre-start outside Rex server process (e.g. `rex config check`).
do
	local calls, rules = run_case({
		env = { HOME = "/Users/test" },
	})
	assert(#calls == 0, "Expected no rex.exec outside Rex server process")
	assert(rules["resume.trust.agy"] ~= nil and rules["resume.trust.agy-gateway"] ~= nil)
end

-- 2. Starts service when Rex server starts and service.json is absent.
do
	local calls, rules = run_case({
		env = {
			HOME = "/Users/test",
			REX_SERVER_START_LOCK_HELD = "1",
		},
	})
	assert(#calls == 1, "Expected opencode service start call")
	assert(calls[1].argv[1] == "/bin/zsh")
	assert(calls[1].argv[2] == "-lc")
	assert(calls[1].argv[3] == "opencode service start")
	assert(calls[1].opts.timeout == 6)
	assert(calls[1].opts.stdout == false and calls[1].opts.stderr == false)
	assert(rules["resume.trust.agy"] ~= nil and rules["resume.trust.agy-gateway"] ~= nil)
end

-- 3. Skips start when service.json points to a live opencode process.
do
	local calls = run_case({
		env = {
			HOME = "/Users/test",
			REX_SERVER_LOG_PATH = "/tmp/rex.log",
		},
		files = {
			["/Users/test/.local/state/opencode/service.json"] = '{"pid":54904,"url":"http://127.0.0.1:49374"}',
		},
		on_exec = function(argv)
			assert(argv[1] == "/bin/ps" and argv[3] == "54904")
			return { ok = true, code = 0, stdout = "/opt/homebrew/Cellar/opencode-v2/2.5.1/bin/opencode\n" }
		end,
	})
	assert(#calls == 1, "Expected only ps liveness check when already running")
end

-- 4. Starts service when service.json PID is stale or belongs to another process.
do
	local calls = run_case({
		env = {
			HOME = "/Users/test",
			XDG_STATE_HOME = "/Users/test/xdg-state",
			REX_SERVER_READY_PATH = "/tmp/ready.fifo",
		},
		files = {
			["/Users/test/xdg-state/opencode/service.json"] = '{"pid":12345}',
		},
		on_exec = function(argv)
			if argv[1] == "/bin/ps" then
				return { ok = true, code = 0, stdout = "/usr/bin/python3\n" }
			end
			return { ok = true, code = 0, stdout = "" }
		end,
	})
	assert(#calls == 2, "Expected ps check followed by opencode service start")
	assert(calls[1].argv[1] == "/bin/ps" and calls[1].argv[3] == "12345")
	assert(calls[2].argv[1] == "/bin/zsh" and calls[2].argv[3] == "opencode service start")
end

-- 5. Uses rex.json.decode when provided and still works with function rex.exec.
do
	local decoded_called = false
	local calls = run_case({
		exec_as_callable_table = false,
		env = {
			HOME = "/Users/test",
			REX_SERVER_START_LOCK_HELD = "1",
		},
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
			assert(argv[1] == "/bin/ps" and argv[3] == "4242")
			return { ok = true, code = 0, stdout = ".opencode\n" }
		end,
	})
	assert(decoded_called, "Expected rex.json.decode to be used")
	assert(#calls == 1)
end

-- 6. Never aborts resume.lua load if rex.exec throws an error.
do
	local calls, rules = run_case({
		env = {
			HOME = "/Users/test",
			REX_SERVER_START_LOCK_HELD = "1",
		},
		on_exec = function()
			error("exec boom")
		end,
	})
	assert(#calls == 1)
	assert(rules["resume.trust.agy"] ~= nil and rules["resume.trust.agy-gateway"] ~= nil)
end

print("PASS: opencode service pre-start skips check mode, respects live PID, starts when missing/stale, and fails safely")
