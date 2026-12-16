return {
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
