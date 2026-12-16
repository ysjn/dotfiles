local config_dir = os.getenv("HOME") .. "/dev/dotfiles/rex/"

dofile(config_dir .. "actions.lua")
dofile(config_dir .. "resume.lua")
dofile(os.getenv("HOME") .. "/.local/share/nvim/lazy/smart-splits-backend-rex/rex/lua/smart-splits-rex/init.lua").setup()
require("rexpack").setup(dofile(config_dir .. "rexpack_config.lua"))
dofile(config_dir .. "keybindings.lua")()
