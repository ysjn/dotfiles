-- Run with: luajit rex/tests/copy-mode-routing.lua
local root = assert(debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])"))
local bindings, options = {}, nil
local process, process_error, invoke_error, invoked = nil, nil, nil, 0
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
			invoke = function(name)
				assert(name == "copy_mode")
				invoked = invoked + 1
				return {}, invoke_error
			end,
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
			if name == "copy-mode" then
				return { setup = function(value)
					options = value
					assert(value.nvim == os.getenv("HOME") .. "/dev/dotfiles/rex/copy-mode-nvim")
				end }
			end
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
					assert(type(settings.spec) == "table" and #settings.spec == 2)
					for _, spec in ipairs(settings.spec) do
						if spec.name == "rex-copy-mode" then
							assert(spec.dev == false and spec.dir == nil, "Copy mode uses its managed checkout")
							assert(spec.name == "rex-copy-mode" and spec.main == "copy-mode")
							assert(spec.url == "git@github-ysjn:CJNE/rex-copy-mode.git")
						else
							assert(spec.name == "rexflash" and spec.main == "rexflash")
							assert(spec.dir == os.getenv("HOME") .. "/dev/rexflash", "Rexflash uses the shared development checkout")
							assert(spec.url == nil and spec.branch == nil and spec.dev == nil)
							assert(table.concat(spec.build, " ") == "/opt/homebrew/bin/cargo build --release --locked")
						end
						spec.config({ main = spec.main, dir = spec.dir or data_dir .. "/rex/rexpack/" .. spec.name })
					end
				end,
			}
		end,
	},
	{ __index = _G }
)
setfenv(config, environment)
config()
assert(options and options.key == false, "The plugin must not install its default shortcut")
assert(bindings["f6"] == nil and bindings["ctrl+a>enter"] == nil)
assert(bindings["ctrl+shift+l"] == nil, "Rex must release the old shortcut")
local route = assert(bindings["ctrl+k>y"])
local focus_activity = assert(bindings["ctrl+k>a"])
process = { foreground = { name = "codex" } }
assert(route(context) == true and sent == "\27[108;6u" and invoked == 0, "Codex must receive Ctrl+Shift+L")
assert(focus_activity(context) == true and sent == "\27OS" and invoked == 0, "Codex must receive F4")
sent, write_error = nil, "terminal write failed"
local ok, err = pcall(route, context)
assert(not ok and tostring(err):find(write_error, 1, true) and not sent and invoked == 0)
write_error = nil
for index, name in ipairs({ "nvim", "zsh" }) do
	process = { foreground = { name = name } }
	assert(focus_activity(context) == true and invoked == index - 1 and not sent, "Consume the activity shortcut in " .. name)
	assert(route(context) == true and invoked == index and not sent, name .. " must open Rex copy mode")
end
assert(focus_activity({}) == true and invoked == 2 and not sent, "No pane means no lookup or key injection")
process = { last_exit = { exit_code = 0 } }
assert(route(context) == true and invoked == 3, "Exited terminals must remain copyable")
process, process_error = nil, "process lookup failed"
ok, err = pcall(route, context)
assert(not ok and tostring(err):find(process_error, 1, true) and invoked == 3)
process, process_error, invoke_error = {}, nil, "copy mode failed"
ok, err = pcall(route, context)
assert(not ok and tostring(err):find(invoke_error, 1, true))
print("PASS: Ctrl+K then y routes copy mode, Ctrl+K then a sends F4 only to Codex, and errors are reported")
