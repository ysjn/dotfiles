return function()
	local prefix = "ctrl+k>"
	local directions = { h = "left", j = "down", k = "up", l = "right" }

	rex.bind("shift+cmd+p", "client.palette.toggle")

	-- TODO: shortcut: Codex main-view scroll keys are fixed, migrate to Codex keymap settings once supported.
	rex.bind("ctrl+b", "agent_line_scroll", { direction = "up", key = "ctrl+b" })
	rex.bind("ctrl+f", "agent_line_scroll", { direction = "down", key = "ctrl+f" })

	rex.bind("alt+h", "smart_splits_focus", { direction = "left", key = "alt+h" })
	rex.bind("alt+l", "smart_splits_focus", { direction = "right", key = "alt+l" })
	rex.bind("alt+j", "client.tab.next")
	rex.bind("alt+k", "client.tab.previous")

	rex.bind(prefix .. "v", "pane.split.right")
	rex.bind(prefix .. "shift+v", "pane.split.left")
	rex.bind(prefix .. "h", "pane.split.down")

	rex.bind(prefix .. "z", "pane.zoom")

	rex.bind(prefix .. "x", "close_pane_or_session")
	rex.bind(prefix .. "shift+x", "session.undo_close")

	rex.bind(prefix .. "c", "client.tab.new")
	rex.bind(prefix .. "shift+c", "session.new")

	for index = 1, 9 do
		rex.bind(prefix .. index, "session_goto_number", { index = index })
	end

	for key, direction in pairs(directions) do
		rex.bind("alt+shift+" .. key, "smart_splits_resize", { direction = direction, key = "alt+shift+" .. key })
		rex.bind(prefix .. "shift+" .. key, "pane.move." .. direction)
	end

	rex.bind(prefix .. "shift+e", "pane.balance")
	rex.bind(prefix .. "b", "client.sidebar.toggle")

	rex.bind(prefix .. "y", "pane.copy_mode.enter")

	rex.bind(prefix .. "f", "rexflash_hint")
	rex.bind(prefix .. "/", "rexflash_flash")
	rex.bind(prefix .. "k", "attention_jump")
	rex.bind(prefix .. "g", "open_lazygit")

	rex.mode("resize", { exclusive = true })
	rex.bind(prefix .. "r", "client.mode.enter", { name = "resize" })
	for key, direction in pairs(directions) do
		rex.bind("resize/" .. key, "pane.resize", { direction = direction })
	end
	rex.bind("resize/enter", "client.mode.exit")
	rex.bind("resize/escape", "client.mode.exit")
end
