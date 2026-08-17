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
vim.opt.completeopt = { "fuzzy", "menuone", "noselect", "noinsert", "popup" }
vim.opt.autocomplete = true
vim.opt.pumborder = "rounded"

vim.pack.add({
	"https://github.com/catppuccin/nvim",
	"https://github.com/nvim-lualine/lualine.nvim",
	"https://github.com/lewis6991/gitsigns.nvim",
	"https://github.com/neovim/nvim-lspconfig",
})

vim.cmd("colorscheme catppuccin")

require('lualine').setup({ sections = { lualine_b = { 'branch' }, lualine_x = { 'lsp_status' }, lualine_y = { 'diagnostics' } } })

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
vim.keymap.set("n", "<leader>d", vim.diagnostic.setqflist)
vim.keymap.set('n', '<leader>r', vim.lsp.buf.references)
vim.keymap.set('n', '<leader>s', vim.lsp.buf.workspace_symbol)

-- search in files
vim.opt.grepprg = "rg --vimgrep --smart-case --hidden"
vim.keymap.set("n", "\\", function()
	vim.ui.input({ prompt = "Grep: " }, function(pattern)
		if not pattern then return end
		vim.cmd("silent grep! " .. vim.fn.fnameescape(pattern))
		vim.cmd("copen")
	end)
end, { silent = true })

-- easier quitting
vim.keymap.set('n', '<c-q>', '<cmd>q<cr>')

-- Move around splits with <C-hjkl>
vim.keymap.set('n', '<c-h>', '<cmd>wincmd h<cr><cmd>wincmd =<cr>')
vim.keymap.set('n', '<c-j>', '<cmd>wincmd j<cr><cmd>wincmd =<cr>')
vim.keymap.set('n', '<c-k>', '<cmd>wincmd k<cr><cmd>wincmd =<cr>')
vim.keymap.set('n', '<c-l>', '<cmd>wincmd l<cr><cmd>wincmd =<cr>')

-- maintain visual selection after indenting
vim.keymap.set('v', '<', '<gv', { remap = true })
vim.keymap.set('v', '>', '>gv', { remap = true })

-- quickfix
vim.keymap.set('n', '<space>', '<cmd>cclose<cr>')
vim.keymap.set('n', ']q', '<cmd>cnext<CR>')
vim.keymap.set('n', '[q', '<cmd>cprev<CR>')

-- clear search highlighting
vim.keymap.set('n', '<leader>c', '<cmd>nohlsearch<cr>')

-- git stuff
local gitsigns = require('gitsigns')
vim.keymap.set('n', '<leader>g', gitsigns.blame)
vim.keymap.set('n', ']c', function() gitsigns.nav_hunk('next') end)
vim.keymap.set('n', '[c', function() gitsigns.nav_hunk('prev') end)

-- fzf for fuzzy file finding and grepping
function execute_fzf(cmd, callback)
	local buf_id = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_open_win(buf_id, true, {
		relative = 'editor',
		row = 5,
		col = 10,
		width = vim.o.columns - 20,
		height = vim.o.lines - 14,
	})

	vim.fn.termopen(cmd, {
		on_exit = function(_, exit_code)
			local lines = vim.api.nvim_buf_get_lines(buf_id, 0, -1, false)
			vim.api.nvim_buf_delete(buf_id, { force = true })

			if exit_code ~= 0 then return end

			local action = table.remove(lines, 1)
			local lines = vim.tbl_filter(function(line) return line ~= "" end, lines)

			if #lines == 0 then return end

			callback(action, lines)
		end
	})
	vim.cmd('startinsert')
end

-- find files
vim.keymap.set("n", "<c-p>", function()
	local cmd = "fzf --multi --preview 'cat {}' --preview-window '<80(hidden)' --expect=ctrl-v"
	local callback = function(action, lines)
		if action == "ctrl-v" then
			for _, line in ipairs(lines) do
				vim.cmd('vsplit ' .. vim.fn.fnameescape(line))
			end
		elseif #lines == 1 then
			local filepath = table.remove(lines, 1)
			vim.cmd('edit ' .. vim.fn.fnameescape(filepath))
		else
			vim.fn.setqflist({}, 'r', { title = 'Search', lines = lines, efm = "%f" })
			vim.cmd("copen || cc 1")
		end
	end
	execute_fzf(cmd, callback)
end)


vim.keymap.set("n", "<leader>x", function()
	local cmd = "echo '' | fzf --multi --expect=ctrl-v  " ..
	    "--bind 'change:reload:rg --vimgrep --smart-case -- {q} || true' "

	function parse_line(line)
		local filepath, lnum, col, _ = string.match(line, "^([^:]+):(%d+):(%d+):(.*)$")
		return filepath, tonumber(lnum), tonumber(col)
	end

	local callback = function(action, lines)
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
			vim.fn.setqflist({}, 'r', { title = 'Search', lines = lines, efm = "%f:%l:%c:%m" })
			vim.cmd("copen || cc 1")
		end
	end

	execute_fzf(cmd, callback)
end)
