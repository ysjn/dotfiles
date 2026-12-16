-- Run with: luajit rex/tests/copy-mode-routing.lua
local root = assert(debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])"))
local bindings = {}
local process, process_error, perform_error, performed = nil, nil, nil, 0
local sent, write_error
local context = { session_id = "test-session", block_id = "test-block" }
local config = assert(loadfile(root .. "../init.lua"))
local environment
environment = setmetatable(
	{
		rex = {
			bind = function(key, fn)
				bindings[key] = fn
			end,
			action = function() end,
			mode = function() end,
			block = {
				call = function(creator, method, args)
					assert(creator == "com.superlogical.terminal")
					assert(args.session_id == context.session_id and args.block_id == context.block_id)
					if method == "process" then
						return process, process_error
					end
					assert(method == "write")
					if write_error then return nil, write_error end
					sent = args.args.data
					return { bytes_written = #sent }
				end,
			},
			client = {
				perform = function(args)
					assert(type(args) == "table" and args.action == "pane.copy_mode.enter")
					performed = performed + 1
					if perform_error then return nil, perform_error end
					return {}
				end,
			},
		},
		dofile = function(file)
			if file:match("/smart%-splits%-rex/init%.lua$") then
				return { setup = function() end }
			end
			if file:match("/actions%.lua$") then return end
			local filename = assert(file:match("/([^/]+%.lua)$"))
			local chunk = assert(loadfile(root .. "../" .. filename))
			return setfenv(chunk, environment)()
		end,
		require = function(name)
			local data_dir = os.getenv("XDG_DATA_HOME") or os.getenv("HOME") .. "/.local/share"
			if name == "rexflash" then
				return function(value)
					assert(not value.hint_key and not value.flash_key, "Plugin shortcuts belong in keybindings.lua")
					assert(value.bin == os.getenv("HOME") .. "/dev/rexflash/target/release/rexflash")
					assert(value.main_action == ":open:" and value.nvim == "/opt/homebrew/bin/nvim")
					assert(value.ctrl_action == ":paste:" and value.shift_action == ":copy:")
				end
			end
			assert(name == "rexpack")
			return {
				setup = function(settings)
					local config_dir = os.getenv("HOME") .. "/dev/dotfiles/rex/"
					assert(settings.lockfile == config_dir .. "rexpack-lock.json")
					assert(type(settings.spec) == "table" and #settings.spec == 1)
					local spec = settings.spec[1]
					assert(spec.name == "rexflash" and spec.main == "rexflash")
					assert(spec.dir == os.getenv("HOME") .. "/dev/rexflash", "Rexflash uses the shared development checkout")
					assert(spec.url == nil and spec.branch == nil and spec.dev == nil)
					assert(table.concat(spec.build, " ") == "/opt/homebrew/bin/cargo build --release --locked")
					spec.config({ main = spec.main, dir = spec.dir or data_dir .. "/rex/rexpack/" .. spec.name })
				end,
			}
		end,
	},
	{ __index = _G }
)
setfenv(config, environment)
config()
assert(bindings["f6"] == nil and bindings["ctrl+a>enter"] == nil)
assert(bindings["ctrl+shift+l"] == nil, "Rex must release the old shortcut")
local route = assert(bindings["ctrl+k>y"])
local focus_activity = assert(bindings["ctrl+k>a"])
process = { foreground = { name = "codex" } }
assert(route(context) == true and sent == "\27[108;6u" and performed == 0, "Codex must receive Ctrl+Shift+L")
assert(focus_activity(context) == true and sent == "\27OS" and performed == 0, "Codex must receive F4")
sent, write_error = nil, "terminal write failed"
local ok, err = pcall(route, context)
assert(not ok and tostring(err):find(write_error, 1, true) and not sent and performed == 0)
write_error = nil
for index, name in ipairs({ "nvim", "zsh" }) do
	process = { foreground = { name = name } }
	assert(focus_activity(context) == true and performed == index - 1 and not sent, "Consume the activity shortcut in " .. name)
	assert(route(context) == true and performed == index and not sent, name .. " must open built-in Rex copy mode")
end
assert(focus_activity({}) == true and performed == 2 and not sent, "No pane means no lookup or key injection")
process = { last_exit = { exit_code = 0 } }
assert(route(context) == true and performed == 3, "Exited terminals must remain copyable")
process, process_error = nil, "process lookup failed"
ok, err = pcall(route, context)
assert(not ok and tostring(err):find(process_error, 1, true) and performed == 3)
process, process_error, perform_error = {}, nil, "copy mode failed"
ok, err = pcall(route, context)
assert(not ok and tostring(err):find(perform_error, 1, true))
print("PASS: Ctrl+K then y routes built-in copy mode, Ctrl+K then a sends F4 only to Codex, and errors are reported")
