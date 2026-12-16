-- Run with: luajit rex/tests/codex-page-scroll.lua
local root = assert(debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])"))
local actions, bindings, sent, queued = {}, {}, {}, {}
local context = { session_id = "test-session", block_id = "test-block" }
local process, process_error, modes, modes_error, lookups, write_fails, write_error
local env = setmetatable({
	rex = {
		action = function(spec) actions[spec.name] = spec end,
		bind = function(key, action, args) bindings[key] = { action = action, args = args } end,
		mode = function() end,
		block = { call = function(creator, method, args)
			assert(creator == "com.superlogical.terminal")
			assert(args.session_id == context.session_id and args.block_id == context.block_id)
			if method == "process" then
				lookups = lookups + 1
				return process, process_error
			end
			if method == "modes" then
				return modes, modes_error
			end
			assert(method == "write" and type(args.args.data) == "string")
			if write_fails then return nil, write_error end
			sent[#sent + 1] = args.args.data
			return { bytes_written = #args.args.data }
		end },
		client = {
			queue = function(action, args)
				queued[#queued + 1] = { action = action, args = args }
			end,
		},
	},
}, { __index = _G })
local load_actions = assert(loadfile(root .. "../actions.lua"))
setfenv(load_actions, env)
load_actions()
local keybindings = assert(loadfile(root .. "../keybindings.lua"))
setfenv(keybindings, env)
keybindings()()

local action = assert(actions.agent_line_scroll)
assert(action.repeats == true, "Scroll action must support key repeat")

for key, spec in pairs({
	b = { direction = "up", page = "\27[5~", opencode_line = "\27[121;7u", lines = -3 },
	f = { direction = "down", page = "\27[6~", opencode_line = "\27[101;7u", lines = 3 },
}) do
	local binding = assert(bindings["ctrl+" .. key])
	assert(binding.action == "agent_line_scroll")
	assert(binding.args.direction == spec.direction and binding.args.key == "ctrl+" .. key)

	process, process_error, modes, modes_error, lookups, sent, queued =
		{ foreground = { name = "codex" } }, nil, { screen = "primary" }, nil, 0, {}, {}
	action.run(context, binding.args)
	assert(#sent == 1 and sent[1] == spec.page:rep(3) and #queued == 0,
		"Codex shortcut must send three line-scroll keys")

	for _, foreground in ipairs({
		{ name = "opencode" },
		{ name = ".opencode" },
	}) do
		process, modes, sent, queued = { foreground = foreground }, { screen = "alternate" }, {}, {}
		action.run(context, binding.args)
		assert(#sent == 1 and sent[1] == spec.opencode_line:rep(3) and #queued == 0,
			"OpenCode shortcut must send three default line-scroll keys")
	end

	for _, foreground in ipairs({
		{ name = "antigravity" },
		{ name = "agy" },
		{ name = "node", script = "/Users/jyoshida/.codex/skills/gemini-double-check/scripts/gateway.ts" },
	}) do
		process, modes, sent, queued = { foreground = foreground }, { screen = "primary" }, {}, {}
		action.run(context, binding.args)
		assert(#sent == 0 and #queued == 1,
			"Antigravity primary screen must queue client.scroll.lines")
		assert(queued[1].action == "client.scroll.lines" and queued[1].args.count == spec.lines)

		modes, sent, queued = { screen = "alternate" }, {}, {}
		action.run(context, binding.args)
		assert(#sent == 0 and #queued == 1,
			"Antigravity alternate screen must forward the original key")
		assert(queued[1].action == "pane.send_key" and queued[1].args.key == "ctrl+" .. key)
	end

	for _, foreground in ipairs({
		{ name = "zsh" },
		{ name = "nvim" },
		{ name = "ssh" },
		{ name = "node", script = "/tmp/other.ts" },
	}) do
		process, modes, sent, queued = { foreground = foreground }, { screen = "primary" }, {}, {}
		action.run(context, binding.args)
		assert(#sent == 0 and #queued == 1,
			"Other programs must receive the original key via pane.send_key")
		assert(queued[1].action == "pane.send_key" and queued[1].args.key == "ctrl+" .. key)
	end
	process, sent, queued = { last_exit = { exit_code = 0 } }, {}, {}
	action.run(context, binding.args)
	assert(#sent == 0 and #queued == 1 and queued[1].action == "pane.send_key" and queued[1].args.key == "ctrl+" .. key)

	lookups, sent, queued = 0, {}, {}
	action.run({}, binding.args)
	assert(lookups == 0 and #sent == 0 and #queued == 0, "No pane means no lookup or key injection")

	process, process_error = nil, "process lookup failed"
	local ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find(process_error, 1, true) and #sent == 0 and #queued == 0)
	process_error = nil
	ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find("Cannot determine the foreground process", 1, true))

	process, write_fails, write_error = { foreground = { name = "codex" } }, true, "write failed"
	ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find(write_error, 1, true) and #sent == 0 and #queued == 0)
	write_error = nil
	ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find("Cannot send page key to Codex", 1, true) and #sent == 0)
	write_fails = false

	process, write_fails, write_error = { foreground = { name = "opencode" } }, true, "write failed"
	ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find(write_error, 1, true) and #sent == 0 and #queued == 0)
	write_error = nil
	ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find("Cannot send line scroll key to OpenCode", 1, true) and #sent == 0)
	write_fails = false

	process, modes, modes_error = { foreground = { name = "antigravity" } }, nil, "modes failed"
	ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find(modes_error, 1, true) and #queued == 0)
	modes_error = nil
	ok, err = pcall(action.run, context, binding.args)
	assert(not ok and tostring(err):find("Cannot determine the terminal screen mode", 1, true) and #queued == 0)
end
print("PASS: Codex and Antigravity three-line scrolling, passthrough via pane.send_key, repeat support, and error handling")
