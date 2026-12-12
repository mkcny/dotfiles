vim.opt.number = true
vim.opt.clipboard = "unnamed"
vim.g.mapleader = ","
vim.opt.ts = 4
vim.opt.winwidth = 120
vim.opt.winborder = "rounded"
vim.opt.ignorecase = true
vim.opt.smartcase = true
vim.opt.signcolumn = 'yes'
vim.opt.swapfile = false
vim.opt.complete:append("o")
vim.opt.completeopt = { "fuzzy", "menuone", "noselect", "popup", "preselect" }
vim.opt.autocomplete = true
vim.opt.pumborder = "rounded"
vim.opt.switchbuf = { "useopen", "uselast" }
vim.opt.list = true
vim.opt.listchars = { tab = "→ ", trail = "·", nbsp = "␣" }

vim.pack.add({
	"https://github.com/catppuccin/nvim",
	"https://github.com/lewis6991/gitsigns.nvim",
	"https://github.com/neovim/nvim-lspconfig",
})

vim.cmd("colorscheme catppuccin")

-- status line
function _G.lsp_busy()
	return vim.iter(vim.lsp.get_clients()):any(function(c) return next(c.progress.pending) ~= nil end) and "󰔟 " or ""
end

vim.api.nvim_create_autocmd("LspProgress", { command = "redrawstatus" })
vim.opt.rulerformat = " %{v:lua.lsp_busy()}%l:%c  "

local c = require("catppuccin.palettes").get_palette()
vim.api.nvim_set_hl(0, "StatusLine", { fg = c.text, bg = c.crust })
vim.api.nvim_set_hl(0, "StatusLineNC", { fg = c.overlay1, bg = c.mantle })

-- lsp
vim.lsp.enable({ "lua_ls", "rust_analyzer", "gleam", "sorbet", "rubocop", "ts_ls", "zls" })

local s = vim.diagnostic.severity
vim.diagnostic.config({ signs = { text = { [s.ERROR] = "", [s.WARN] = "", [s.HINT] = "", [s.INFO] = "", } } })

vim.api.nvim_create_autocmd("BufWritePre", { callback = function(_) vim.lsp.buf.format() end })

vim.api.nvim_create_autocmd("DiagnosticChanged", {
	callback = function()
		if vim.fn.getqflist({ title = 0 }).title == "Diagnostics" then
			vim.diagnostic.setqflist({ open = false })
		end
	end
})

vim.keymap.set("n", "<leader>d", vim.diagnostic.setqflist)
vim.keymap.set('n', 'gd', vim.lsp.buf.definition)
vim.keymap.set('n', '<leader>t', function() vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled()) end)
vim.keymap.set('n', '<leader>r', vim.lsp.buf.references)
vim.keymap.set('n', '<leader>s', vim.lsp.buf.workspace_symbol)

-- easier quitting
vim.keymap.set('n', '<c-q>', '<cmd>q<cr>')

-- Move around splits with <C-hjkl>
vim.keymap.set('n', '<c-h>', '<cmd>wincmd h<cr><cmd>wincmd =<cr>')
vim.keymap.set('n', '<c-j>', '<cmd>wincmd j<cr><cmd>wincmd =<cr>')
vim.keymap.set('n', '<c-k>', '<cmd>wincmd k<cr><cmd>wincmd =<cr>')
vim.keymap.set('n', '<c-l>', '<cmd>wincmd l<cr><cmd>wincmd =<cr>')

-- maintain visual selection after indenting
vim.keymap.set('x', '<', '<gv')
vim.keymap.set('x', '>', '>gv')

-- quickfix
vim.keymap.set('n', '<space>', '<cmd>cclose<cr>')

-- clear search highlighting
vim.keymap.set('n', '<leader>c', '<cmd>nohlsearch<cr>')

-- git stuff
local gitsigns = require('gitsigns')
vim.keymap.set('n', '<leader>g', gitsigns.blame)
vim.keymap.set('n', ']c', function() gitsigns.nav_hunk('next') end)
vim.keymap.set('n', '[c', function() gitsigns.nav_hunk('prev') end)

-- fzf helper for fuzzy file finding and grepping
local execute_fzf = function(cmd, callback)
	local buf_id = vim.api.nvim_create_buf(false, true)
	local row = math.min(5, math.floor(vim.o.lines / 5))
	local col = math.min(10, math.floor(vim.o.columns / 8))
	vim.api.nvim_open_win(buf_id, true, {
		relative = 'editor',
		row = row,
		col = col,
		width = vim.o.columns - 2 * col,
		height = math.max(1, vim.o.lines - 2 * row - 4),
	})

	local output = vim.fn.tempname()
	vim.fn.jobstart(cmd .. ' > ' .. vim.fn.shellescape(output), {
		term = true,
		on_exit = function(_, exit_code)
			local lines = exit_code == 0 and vim.fn.readfile(output) or {}
			vim.fn.delete(output)
			if vim.api.nvim_buf_is_valid(buf_id) then
				vim.api.nvim_buf_delete(buf_id, { force = true })
			end

			local action = table.remove(lines, 1)
			lines = vim.tbl_filter(function(line) return line ~= "" end, lines)
			if #lines > 0 then callback(action, lines) end
		end
	})
	vim.cmd('startinsert')
end

-- find files
vim.keymap.set("n", "<c-p>", function()
	execute_fzf(
		"fzf --multi --preview 'cat {}' --preview-window '<80(hidden)' --expect=ctrl-v",
		function(action, lines)
			if action == "ctrl-v" then
				for _, line in ipairs(lines) do
					vim.cmd('vsplit ' .. vim.fn.fnameescape(line))
				end
			elseif #lines == 1 then
				vim.cmd('edit ' .. vim.fn.fnameescape(lines[1]))
			else
				vim.fn.setqflist({}, ' ', { title = 'Search', lines = lines, efm = "%f" })
				vim.cmd("copen || cc 1")
			end
		end)
end)

-- find in files
vim.keymap.set("n", "\\", function()
	local cmd = "fzf --disabled --multi --expect=ctrl-v < /dev/null " ..
	    "--bind 'change:reload:test -n {q} && sleep 0.1 && rg --vimgrep --smart-case -- {q} || true'"

	local callback = function(action, lines)
		local parse_line = function(line)
			local filepath, lnum, col, _ = string.match(line, "^([^:]+):(%d+):(%d+):(.*)$")
			return filepath, tonumber(lnum), tonumber(col)
		end

		if action == "ctrl-v" then
			for _, line in ipairs(lines) do
				local filepath, lnum, col = parse_line(line)
				vim.cmd('vsplit ' .. vim.fn.fnameescape(filepath))
				vim.api.nvim_win_set_cursor(0, { lnum, col - 1 })
			end
		elseif #lines == 1 then
			local filepath, lnum, col = parse_line(lines[1])
			vim.cmd('edit ' .. vim.fn.fnameescape(filepath))
			vim.api.nvim_win_set_cursor(0, { lnum, col - 1 })
		else
			vim.fn.setqflist({}, ' ', { title = 'Search', lines = lines, efm = "%f:%l:%c:%m" })
			vim.cmd("copen || cc 1")
		end
	end

	execute_fzf(cmd, callback)
end)
