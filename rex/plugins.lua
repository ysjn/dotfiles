return {
	{
		name = "rex-copy-mode",
		url = "git@github-ysjn:CJNE/rex-copy-mode.git",
		main = "copy-mode",
		dev = false,
		config = function(plugin)
			require(plugin.main).setup({
				key = false,
				nvim = os.getenv("HOME") .. "/dev/dotfiles/rex/copy-mode-nvim",
				rex = "/Applications/Rex Beta.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex",
			})
		end,
	},
	{
		name = "rexflash",
		dir = os.getenv("HOME") .. "/dev/rexflash",
		main = "rexflash",
		build = { "/opt/homebrew/bin/cargo", "build", "--release", "--locked" },
		config = function(plugin)
			require(plugin.main)({
				bin = plugin.dir .. "/target/release/rexflash",
				main_action = ":open:",
				nvim = "/opt/homebrew/bin/nvim",
				ctrl_action = ":paste:",
				shift_action = ":copy:",
			})
		end,
	},
}
