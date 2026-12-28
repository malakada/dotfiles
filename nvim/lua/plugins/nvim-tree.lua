-- File explorer. nvim-tree replaces NERDTree (+ vim-devicons +
-- vim-nerdtree-syntax-highlight). It uses nvim-web-devicons for icons, so they
-- render reliably with no bracket/conceal hacks, and it auto-refreshes on disk
-- changes. Keybindings below are mapped to match NERDTree muscle memory.

return {
	"nvim-tree/nvim-tree.lua",
	dependencies = { "nvim-tree/nvim-web-devicons" },
	config = function()
		local api = require("nvim-tree.api")

		-- Keymaps active inside the tree window.
		local function on_attach(bufnr)
			local function opts(desc)
				return { desc = "nvim-tree: " .. desc, buffer = bufnr, noremap = true, silent = true, nowait = true }
			end

			-- Start from nvim-tree's sensible defaults, then layer NERDTree-style
			-- keys on top so the muscle memory carries over.
			api.config.mappings.default_on_attach(bufnr)

			local map = vim.keymap.set
			-- Opening files
			map("n", "o", api.node.open.edit, opts("Open"))
			map("n", "i", api.node.open.horizontal, opts("Open: Horizontal Split"))
			map("n", "s", api.node.open.vertical, opts("Open: Vertical Split"))
			map("n", "t", api.node.open.tab, opts("Open: New Tab"))
			-- Folders / navigation
			map("n", "x", api.node.navigate.parent_close, opts("Close Directory"))
			map("n", "X", api.tree.collapse_all, opts("Collapse All"))
			map("n", "O", api.tree.expand_all, opts("Expand All"))
			map("n", "p", api.node.navigate.parent, opts("Go to Parent"))
			map("n", "u", api.tree.change_root_to_parent, opts("Up a Directory"))
			map("n", "C", api.tree.change_root_to_node, opts("CD into Directory"))
			-- Misc
			map("n", "I", api.tree.toggle_hidden_filter, opts("Toggle Hidden Files"))
			map("n", "R", api.tree.reload, opts("Refresh"))
			map("n", "?", api.tree.toggle_help, opts("Help"))
			map("n", "q", api.tree.close, opts("Close"))
		end

		require("nvim-tree").setup({
			on_attach = on_attach,
			hijack_netrw = false, -- leave netrw alone so vim-vinegar still works
			sort = { sorter = "case_sensitive" },
			view = { width = 35, side = "left" },
			renderer = {
				group_empty = true,
				indent_markers = { enable = true },
			},
			filters = {
				dotfiles = false, -- show hidden files by default (like NERDTreeShowHidden=1)
				-- git_ignored would hide gitignored dotfiles like .env; the custom
				-- filter hides ignored paths but lets those through.
				git_ignored = false,
				custom = Utils.ignored.hide,
			},
			-- Modern niceties NERDTree lacked:
			update_focused_file = { enable = true }, -- highlight/follow the current buffer
			filesystem_watchers = { enable = true }, -- auto-refresh when files change on disk
			git = { enable = true }, -- show git status in the gutter
			actions = { open_file = { quit_on_open = false } },
		})

		-- Toggle with backslash, same as the old NERDTree binding.
		vim.keymap.set("n", "<Bslash>", "<cmd>NvimTreeToggle<CR>", { noremap = true, silent = true })

		-- Open the tree on startup: no args -> sidebar; a directory arg -> root there.
		vim.api.nvim_create_autocmd("VimEnter", {
			callback = function(data)
				local is_dir = vim.fn.isdirectory(data.file) == 1
				if vim.fn.argc() == 0 then
					api.tree.open()
				elseif is_dir then
					vim.cmd.cd(data.file)
					api.tree.open()
				end
			end,
		})

		-- Make :q exit nvim in one step whenever the only things left would be
		-- the tree and/or an empty buffer (no real file open) — whether you :q
		-- from a file window, the empty buffer, or the tree itself. Extra file
		-- splits keep nvim open as normal.
		local function is_real_window(win)
			local cfg = vim.api.nvim_win_get_config(win)
			if cfg.relative ~= "" then
				return false -- floating window (popups, etc.)
			end
			local buf = vim.api.nvim_win_get_buf(win)
			if vim.bo[buf].filetype == "NvimTree" then
				return false -- the tree
			end
			-- an empty, unnamed, unmodified scratch buffer doesn't count
			if vim.api.nvim_buf_get_name(buf) == "" and vim.bo[buf].buftype == "" and not vim.bo[buf].modified then
				return false
			end
			return true
		end

		vim.api.nvim_create_autocmd("QuitPre", {
			callback = function()
				local current = vim.api.nvim_get_current_win()
				-- Will any real file window remain after this one closes?
				local real_remaining = 0
				for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
					if win ~= current and is_real_window(win) then
						real_remaining = real_remaining + 1
					end
				end
				-- Nothing real left: close the leftovers (tree / empty buffers)
				-- so the pending :q on this window exits nvim entirely.
				if real_remaining == 0 then
					for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
						if win ~= current and vim.api.nvim_win_get_config(win).relative == "" then
							pcall(vim.api.nvim_win_close, win, false)
						end
					end
				end
			end,
		})
	end,
}
