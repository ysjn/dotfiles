-- Run with: luajit rex/tests/copy-mode-routing.lua
local root = assert(debug.getinfo(1, "S").source:gsub("^@", ""):match("^(.*[/\\])"))
local bindings = {}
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
			set = function() end,
			match = { uuid = {} },
		},
		dofile = function(file)
			if file:match("/smart%-splits%-rex/init%.lua$") then
				return { setup = function() end }
			end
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
assert(bindings["ctrl+k>a"] == nil, "Codex activity shortcut must be removed")
assert(bindings["ctrl+k>y"] == "pane.copy_mode.enter")
print("PASS: Ctrl+K then y directly enters built-in copy mode and rexflash config matches")
