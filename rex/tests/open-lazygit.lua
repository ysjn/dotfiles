-- Run with: luajit rex/tests/open-lazygit.lua
local root = assert(debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])"))
local actions, bindings = {}, {}
local ctx = { session_id = "session:test", block_id = "block:current" }
local process_result, process_err, pwd_result, pwd_err, split_err, last_split, pwd_lookups

local config = assert(loadfile(root .. "../actions.lua"))
setfenv(config, setmetatable({
	rex = {
		bind = function(key, name) bindings[key] = name end,
		action = function(action) actions[action.name] = action.run end,
		mode = function() end,
		call = function(method, args)
			assert(method == "session.new_split", "Unexpected rex.call: " .. tostring(method))
			last_split = args
			if split_err then
				return nil, split_err
			end
			return { block_ids = { "block:lazygit" } }
		end,
		block = {
			call = function(creator, method, args)
				assert(creator == "com.superlogical.terminal")
				assert(args.session_id == ctx.session_id and args.block_id == ctx.block_id)
				if method == "process" then
					return process_result, process_err
				elseif method == "pwd" then
					pwd_lookups = pwd_lookups + 1
					return pwd_result, pwd_err
				end
				error("Unexpected block method: " .. tostring(method))
			end,
		},
	},
}, { __index = _G }))
config()
local keybindings = assert(loadfile(root .. "../keybindings.lua"))
setfenv(keybindings, getfenv(config))()()

assert(bindings["ctrl+k>g"] == "open_lazygit")
local open_lazygit = assert(actions.open_lazygit)

local function reset()
	process_result, process_err = nil, nil
	pwd_result, pwd_err = nil, nil
	split_err, last_split = nil, nil
	pwd_lookups = 0
end

-- Uses foreground process cwd when available.
reset()
process_result = {
	foreground = { cwd = "/Users/test/project" },
	ancestors = { { cwd = "/Users/test/parent" } },
	child = { cwd = "/Users/test/shell" },
}
open_lazygit(ctx)
assert(pwd_lookups == 0)
assert(last_split.session_id == ctx.session_id)
assert(last_split.anchor_id == ctx.block_id)
assert(last_split.direction == "horizontal")
assert(last_split.side == "after")
assert(last_split.focus == true)
assert(last_split.layout.block.flavor == "com.superlogical.terminal.shell")
assert(last_split.layout.block.label == "lazygit")
assert(last_split.layout.block.options.command[1] == "lazygit")
assert(last_split.layout.block.options.cwd == "/Users/test/project")

-- Falls back to nearest ancestor cwd when foreground cwd is absent.
reset()
process_result = {
	foreground = { name = "sudo" },
	ancestors = { { name = "sh" }, { cwd = "/Users/test/ancestor" } },
	child = { cwd = "/Users/test/shell" },
}
open_lazygit(ctx)
assert(last_split.layout.block.options.cwd == "/Users/test/ancestor")

-- Falls back to child cwd when foreground and ancestors lack cwd.
reset()
process_result = {
	foreground = { name = "ssh" },
	child = { cwd = "/Users/test/shell" },
}
open_lazygit(ctx)
assert(last_split.layout.block.options.cwd == "/Users/test/shell")

-- Falls back to OSC 7 file:// pwd and decodes percent-encoding.
reset()
process_err = "process unavailable"
pwd_result = { pwd = "file://macbook.local/Users/test/My%20Repo" }
open_lazygit(ctx)
assert(pwd_lookups == 1)
assert(last_split.layout.block.options.cwd == "/Users/test/My Repo")

-- Accepts plain path in pwd fallback.
reset()
pwd_result = { pwd = "/Users/test/plain-repo" }
open_lazygit(ctx)
assert(last_split.layout.block.options.cwd == "/Users/test/plain-repo")

-- Omits cwd when neither process nor pwd provides one.
reset()
process_err = "unavailable"
pwd_err = "unavailable"
open_lazygit(ctx)
assert(last_split.layout.block.options.cwd == nil)
assert(last_split.layout.block.options.command[1] == "lazygit")

-- Propagates split failure.
reset()
split_err = "split failed"
assert(not pcall(open_lazygit, ctx))

-- Rejects missing session_id or block_id.
reset()
assert(not pcall(open_lazygit, {}))
assert(last_split == nil)

print("PASS: open_lazygit right split, cwd resolution/fallbacks, error handling, and ctrl+k>g binding")
