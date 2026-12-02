local config_dir = os.getenv("HOME") .. "/dev/dotfiles/rex/"

return {
	spec = dofile(config_dir .. "plugins.lua"),
	lockfile = config_dir .. "rexpack-lock.json",
}
