return {
  {
    "nvim-lualine/lualine.nvim",
    dependencies = { "folke/snacks.nvim" },
  },

  {
    "rachartier/tiny-inline-diagnostic.nvim",
    event = "VeryLazy",
    priority = 1000,
    opts = {
      preset = "powerline",
      options = {
        show_source = true,
        virt_texts = { priority = 9999 },
      },
    },
  },

  {
    "Shatur/neovim-ayu",
    lazy = true,
    priority = 1000,
    config = function()
      local colors = require("ayu.colors")
      colors.generate(true)
      require("ayu").setup({
        overrides = {
          Normal = { bg = "None" },
          NormalFloat = { bg = "None" },
          FloatShadow = { bg = "None" },
          FloatShadowThrough = { bg = "None" },
          Visual = { bg = colors.selection_bg },

          SignColumn = { bg = "None" },
          Folded = { bg = "None" },
          FoldColumn = { bg = "None" },
          CursorLine = { bg = "None" },
          CursorColumn = { bg = "None" },

          WinSeparator = {
            fg = colors.panel_border,
            bg = "None",
          },
          VertSplit = {
            fg = colors.panel_border,
            bg = "None",
          },

          ["@lsp.typemod.variable.local"] = { fg = colors.lsp_parameter },
          ["@lsp.type.property.typescriptreact"] = { fg = colors.fg },
          ["@lsp.type.member.typescriptreact"] = { fg = colors.func },
          ["htmlTagName"] = { fg = colors.markup },

          DiagnosticHint = { fg = colors.comment },
          DiagnosticUnderlineHint = {
            sp = colors.comment,
            undercurl = true,
          },
        },
      })

      local ayu_lualine = require("lualine.themes.ayu")
      ayu_lualine.normal.b.bg = "None"
      ayu_lualine.insert.b.bg = "None"
      ayu_lualine.visual.b.bg = "None"
      ayu_lualine.replace.b.bg = "None"
      ayu_lualine.normal.c.bg = "None"

      local icons = require("lazyvim.config").icons
      require("lualine").setup({
        options = {
          theme = ayu_lualine,
          component_separators = { left = "|", right = "|" },
        },
        sections = {
          lualine_a = {
            {
              "mode",
              separator = { left = "", right = "" },
              cond = function()
                return not package.loaded["noice"] or not (require("noice").api.status.mode.has())
              end,
            },
            {
              function()
                return "RECORD"
              end,
              separator = { left = "", right = "" },
              cond = function()
                return package.loaded["noice"] and require("noice").api.status.mode.has()
              end,
              color = {
                fg = colors.bg,
                bg = colors.vcs_removed,
              },
            },
          },
          lualine_c = {
            {
              "diagnostics",
              symbols = {
                error = icons.diagnostics.Error,
                warn = icons.diagnostics.Warn,
                info = icons.diagnostics.Info,
                hint = icons.diagnostics.Hint,
              },
            },
            { "filetype", icon_only = true, separator = "", padding = { left = 1, right = 0 } },
            { "filename", file_status = true, path = 1 },
          },
          lualine_z = {},
        },
      })
    end,
  },

  {
    "ibhagwan/fzf-lua",
    opts = {
      hls = {
        search = "ErrorMsg",
        cursorline = "Visual",
      },
    },
  },

  {
    "akinsho/bufferline.nvim",
    opts = function()
      local colors = require("ayu.colors")
      colors.generate(true)
      return {
        options = {
          themable = true,
          show_buffer_close_icons = false,
          always_show_bufferline = true,
          max_name_length = 50,
          name_formatter = function(buf)
            if string.match(buf.path, "/pc/") then
              if string.match(buf.path, "stories") then
                return "[PC][Story]" .. vim.fn.fnamemodify(buf.path, ":t")
              end
              return "[PC]" .. vim.fn.fnamemodify(buf.path, ":t")
            elseif string.match(buf.path, "/smp/") then
              if string.match(buf.path, "stories") then
                return "[SMP][Story]" .. vim.fn.fnamemodify(buf.path, ":t")
              end
              return "[SMP]" .. vim.fn.fnamemodify(buf.path, ":t")
            end
          end,
          indicator = {
            icon = " ",
            style = "icon",
          },
          separator_style = { "", "" },
        },
        highlights = {
          fill = {
            bg = colors.bg,
          },
          background = {
            bg = colors.bg,
          },
          buffer_selected = {
            fg = colors.bg,
            bg = colors.special,
            bold = false,
            italic = false,
          },
          buffer_visible = {
            fg = colors.fg,
            bg = colors.guide_normal,
          },
          modified = {
            fg = colors.vcs_removed,
          },
          modified_selected = {
            fg = colors.vcs_removed,
            bg = colors.special,
          },
          modified_visible = {
            fg = colors.vcs_removed,
            bg = colors.guide_normal,
          },
          duplicate_selected = {
            fg = colors.bg,
            bg = colors.special,
            italic = false,
          },
          duplicate_visible = {
            fg = colors.fg,
            bg = colors.guide_normal,
            italic = false,
          },
          duplicate = {
            italic = false,
          },
        },
      }
    end,
  },

  {
    url = "https://codeberg.org/andyg/leap.nvim",
    config = function()
      local colors = require("ayu.colors")
      colors.generate(true)
      vim.api.nvim_set_hl(0, "LeapBackdrop", { link = "Comment" })
      vim.api.nvim_set_hl(0, "LeapLabelPrimary", {
        fg = colors.bg,
        bg = colors.lsp_parameter,
        bold = true,
      })
    end,
  },

  {
    "b0o/incline.nvim",
    event = "VeryLazy",
    opts = {
      window = {
        margin = { vertical = 0 },
        winhighlight = {
          active = { Normal = "CurSearch" },
          inactive = { Normal = "Pmenu" },
        },
      },
    },
  },

  {
    "tadaa/vimade",
    event = "VeryLazy",
    opts = {
      recipe = {
        "minimalist",
        { animate = true },
      },
      fadelevel = 0.6,
      blocklist = {
        default = {
          highlights = { "LineNr", "DiagnosticHint" },
        },
      },
      enablefocusfading = true,
    },
  },

  {
    "folke/snacks.nvim",
    opts = function()
      local urls = {
        branch = "/tree/{branch}",
        file = "/blob/{branch}/{file}#L{line_start}-L{line_end}",
        permalink = "/blob/{commit}/{file}#L{line_start}-L{line_end}",
        commit = "/commit/{commit}",
      }
      local lazygit_keys = {}
      local rex_block = vim.env.REX_BLOCK
      if rex_block and rex_block ~= "" then
        local function focus_rex_pane(direction)
          return function()
            local cmd = { "rex", "--autostart=false", "focus", "-s", rex_block, direction }
            local ok, err = pcall(vim.system, cmd, { text = true }, function(result)
              if result.code ~= 0 then
                local detail = vim.trim(result.stderr or "")
                Snacks.notify.warn("Rex focus failed: " .. (detail ~= "" and detail or "exit " .. result.code))
              end
            end)
            if not ok then
              Snacks.notify.warn("Could not start Rex: " .. tostring(err))
            end
          end
        end

        lazygit_keys.rex_left = { "<M-h>", focus_rex_pane("left"), mode = "t", desc = "Focus Rex pane left" }
        lazygit_keys.rex_right = { "<M-l>", focus_rex_pane("right"), mode = "t", desc = "Focus Rex pane right" }
      end
      return {
        notifier = { enabled = true },
        lazygit = {
          win = { keys = lazygit_keys },
          config = {
            os = {
              -- Keep file edits in the current tab instead of the preset's --remote-tab.
              edit = [[nvim --server "$NVIM" --remote-send "q" && nvim --server "$NVIM" --remote {{filename}}]],
              editAtLine = [[nvim --server "$NVIM" --remote-send "q" && nvim --server "$NVIM" --remote {{filename}} && nvim --server "$NVIM" --remote-send ":{{line}}<CR>"]],
            },
          },
        },
        dashboard = {
          sections = {
            { section = "header" },
            { section = "keys" },
          },
        },
        gitbrowse = {
          url_patterns = {
            ["ghe"] = urls,
            ["partner"] = urls,
          },
        },
      }
    end,
  },
}
