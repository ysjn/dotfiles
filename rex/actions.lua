local function is_placed(block)
	return block.placement == "placed" and type(block.window_id) == "string" and block.window_id ~= ""
end

local confirming_sessions = {}
rex.action({
	name = "close_pane_or_session",
	title = "Close Pane or Session",
	run = function(ctx)
		if not ctx.session_id or not ctx.block_id then
			error("閉じるpaneを特定できません。", 0)
		end
		if confirming_sessions[ctx.session_id] then
			return
		end
		local result, err = rex.call("session.list_blocks", { session_id = ctx.session_id })
		if not result then
			error(err, 0)
		end
		local blocks = result.blocks or {}
		local current
		for _, block in ipairs(blocks) do
			if block.block_id == ctx.block_id then
				current = block
				break
			end
		end
		if not current then
			error("閉じるpaneの構成が変わりました。", 0)
		end
		if #blocks > 1 then
			if is_placed(current) then
				local window_blocks = 0
				local has_other_window = false
				for _, block in ipairs(blocks) do
					if is_placed(block) then
						if block.window_id == current.window_id then
							window_blocks = window_blocks + 1
						else
							has_other_window = true
						end
					end
				end
				if window_blocks > 1 then
					rex.client.queue("pane.close")
					return
				end
				if has_other_window then
					rex.client.queue("client.tab.close")
					return
				end
			end
			local closed, close_err = rex.call("block.close", {
				session_id = ctx.session_id,
				block_id = ctx.block_id,
			})
			if not closed then
				error(close_err, 0)
			end
			return
		end
		if #blocks ~= 1 or blocks[1].block_id ~= ctx.block_id then
			error("閉じるpaneの構成が変わりました。", 0)
		end
		local view, view_err = rex.call("session.view", { session_id = ctx.session_id })
		if not view then
			error(view_err, 0)
		end
		confirming_sessions[ctx.session_id] = true
		local ok, confirmation, exec_err = pcall(rex.exec, {
			"/usr/bin/osascript",
			"-e",
			[[on run argv
try
	set answer to display dialog "セッション「" & (item 1 of argv) & "」を閉じますか？" & return & "最後のpaneと、そこで実行中の処理を終了します。" with title "Rex" buttons {"キャンセル", "閉じる"} default button "閉じる" cancel button "キャンセル" giving up after 20
	if gave up of answer then return "cancel"
	return "close"
on error number -128
	return "cancel"
end try
end run]],
			view.label or "無題",
		}, { timeout = 25 })
		confirming_sessions[ctx.session_id] = nil
		if not ok then
			error(confirmation, 0)
		end
		if not confirmation then
			error(exec_err, 0)
		end
		if confirmation.timed_out then
			return
		end
		if not confirmation.ok then
			error(confirmation.stderr, 0)
		end
		if not confirmation.stdout:match("^close%s*$") then
			return
		end
		result, err = rex.call("session.list_blocks", { session_id = ctx.session_id })
		if not result then
			error(err, 0)
		end
		local after_blocks = result.blocks or {}
		if #after_blocks ~= 1 or after_blocks[1].block_id ~= ctx.block_id then
			error("確認中にpane構成が変わったため、閉じませんでした。", 0)
		end
		local closed, close_err = rex.call("session.destroy", { session_id = ctx.session_id })
		if not closed then
			error(close_err, 0)
		end
	end,
})

rex.action({
	name = "session_goto_number",
	title = "Go to Session Number",
	args = {
		type = "object",
		properties = { index = { type = "integer", minimum = 1, maximum = 9 } },
		required = { "index" },
		additionalProperties = false,
	},
	run = function(ctx, args)
		local result, err = rex.call("session.list")
		if err ~= nil then
			error(err, 0)
		end
		-- Resolve the server's current session order each time, including reordering.
		local session = (result.sessions or {})[args.index]
		if session then
			rex.client.queue("session.select", { session_id = session.session_id })
		end
	end,
})

rex.action({
	name = "attention_jump",
	title = "Jump to Agent Needing Attention",
	run = function(ctx)
		local sessions, err = rex.call("session.attach_all", { event_scope = "session" })
		if not sessions then
			error(err, 0)
		end
		local priority = { blocked = 1, error = 2, done = 2 }
		local target
		for _, session in ipairs(sessions.sessions or {}) do
			local result, list_err = rex.call("session.list_blocks", { session_id = session.session_id })
			if not result then
				error(list_err, 0)
			end
			for _, block in ipairs(result.blocks or {}) do
				if
					block.creator_name == "com.superlogical.terminal"
					and block.placement == "placed"
					and block.block_id ~= ctx.block_id
				then
					local status, status_err = rex.block.call("com.superlogical.terminal", "program_status", {
						session_id = session.session_id,
						block_id = block.block_id,
					})
					if not status then
						error(status_err, 0)
					end
					for _, record in ipairs(status.records or {}) do
						local rank = priority[record.state]
						-- Reports share the server's timezone; strip it to compare fractional seconds.
						local updated = record.updated_at:gsub("Z$", ""):gsub("[+-]%d%d:%d%d$", "")
						if
							rank
							and (not target or rank < target.rank or (rank == target.rank and updated > target.updated))
						then
							target = {
								session_id = session.session_id,
								window_id = block.window_id,
								block_id = block.block_id,
								rank = rank,
								updated = updated,
							}
						end
					end
				end
			end
		end
		if target then
			local focused, focus_err = rex.call("session.focus_block", {
				session_id = target.session_id,
				block_id = target.block_id,
			})
			if not focused then
				error(focus_err, 0)
			end
			rex.client.queue("session.select", { session_id = target.session_id, window_id = target.window_id })
		end
	end,
})

local function is_opencode_process(foreground)
	if not foreground then
		return false
	end
	return foreground.name == "opencode" or foreground.name == ".opencode"
end

local function is_antigravity_process(foreground)
	if not foreground then
		return false
	end
	if foreground.name == "antigravity" or foreground.name == "agy" then
		return true
	end
	return foreground.name == "node"
		and type(foreground.script) == "string"
		and foreground.script:match("/gemini%-double%-check/scripts/gateway%.ts$") ~= nil
end

rex.action({
	name = "agent_line_scroll",
	title = "Scroll Agent View by Lines",
	repeats = true,
	args = {
		type = "object",
		properties = {
			direction = { type = "string", enum = { "up", "down" } },
			key = { type = "string" },
		},
		required = { "direction", "key" },
		additionalProperties = false,
	},
	run = function(ctx, args)
		local page = args.direction == "up" and "\27[5~" or "\27[6~"
		local lines = args.direction == "up" and -3 or 3
		if not ctx.block_id then
			return
		end
		local process, err = rex.block.call("com.superlogical.terminal", "process", {
			session_id = ctx.session_id,
			block_id = ctx.block_id,
		})
		if not process then
			error(err or "Cannot determine the foreground process for page scrolling", 0)
		end
		local foreground = process.foreground
		if foreground and foreground.name == "codex" then
			local written, write_err = rex.block.call("com.superlogical.terminal", "write", {
				session_id = ctx.session_id,
				block_id = ctx.block_id,
				args = { data = page:rep(3) },
			})
			if not written then
				error(write_err or "Cannot send page key to Codex", 0)
			end
			return
		end
		if is_opencode_process(foreground) then
			-- CSI u for Ctrl+Alt+Y / Ctrl+Alt+E (OpenCode V2 default session.line.up/down).
			local line_key = args.direction == "up" and "\27[121;7u" or "\27[101;7u"
			local written, write_err = rex.block.call("com.superlogical.terminal", "write", {
				session_id = ctx.session_id,
				block_id = ctx.block_id,
				args = { data = line_key:rep(3) },
			})
			if not written then
				error(write_err or "Cannot send line scroll key to OpenCode", 0)
			end
			return
		end
		if is_antigravity_process(foreground) then
			local modes, modes_err = rex.block.call("com.superlogical.terminal", "modes", {
				session_id = ctx.session_id,
				block_id = ctx.block_id,
			})
			if not modes then
				error(modes_err or "Cannot determine the terminal screen mode for Antigravity scrolling", 0)
			end
			if modes.screen == "primary" then
				rex.client.queue("client.scroll.lines", { count = lines })
				return
			end
		end
		rex.client.queue("pane.send_key", { key = args.key })
	end,
})

local function decode_file_url(url)
	if type(url) ~= "string" or url == "" then
		return nil
	end
	if url:sub(1, 1) == "/" then
		return url
	end
	local path = url:match("^file://[^/]*(/.*)$")
	if not path then
		return nil
	end
	return (path:gsub("%%(%x%x)", function(hex)
		return string.char(tonumber(hex, 16))
	end))
end

local function resolve_pane_cwd(session_id, block_id)
	local process = rex.block.call("com.superlogical.terminal", "process", {
		session_id = session_id,
		block_id = block_id,
	})
	if process then
		if process.foreground and type(process.foreground.cwd) == "string" and process.foreground.cwd ~= "" then
			return process.foreground.cwd
		end
		for _, ancestor in ipairs(process.ancestors or {}) do
			if type(ancestor.cwd) == "string" and ancestor.cwd ~= "" then
				return ancestor.cwd
			end
		end
		if process.child and type(process.child.cwd) == "string" and process.child.cwd ~= "" then
			return process.child.cwd
		end
	end
	local pwd_info = rex.block.call("com.superlogical.terminal", "pwd", {
		session_id = session_id,
		block_id = block_id,
	})
	if pwd_info then
		return decode_file_url(pwd_info.pwd)
	end
	return nil
end

rex.action({
	name = "open_lazygit",
	title = "Open Lazygit",
	run = function(ctx)
		if not ctx.session_id or not ctx.block_id then
			error("lazygitを開く基準のpaneを特定できません。", 0)
		end
		local options = {
			command = { "lazygit" },
		}
		local cwd = resolve_pane_cwd(ctx.session_id, ctx.block_id)
		if cwd then
			options.cwd = cwd
		end
		local created, err = rex.call("session.new_split", {
			session_id = ctx.session_id,
			anchor_id = ctx.block_id,
			direction = "horizontal",
			side = "after",
			focus = true,
			layout = {
				block = {
					flavor = "com.superlogical.terminal.shell",
					label = "lazygit",
					options = options,
				},
			},
		})
		if not created then
			error(err, 0)
		end
	end,
})
