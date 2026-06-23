------------------
-- Autocommands --
------------------

-- Syntax enable and colorscheme
-- vim.cmd([[syntax enable]])

-- Don't autocomment new lines after a comment
vim.api.nvim_create_autocmd("FileType", {
	pattern = "*",
	callback = function()
		vim.opt_local.formatoptions:remove({ "r", "o" })
	end,
})

vim.api.nvim_create_autocmd("GUIEnter", {
	pattern = "*",
	command = "set vb t_vb=",
})

-------------------------------------------------------
-- Auto-reload buffers when the file changes on disk --
-------------------------------------------------------

-- `autoread` only reloads on certain events; trigger :checktime ourselves when
-- we come back to nvim or the cursor goes idle so updates land without :e.
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold", "CursorHoldI" }, {
	pattern = "*",
	callback = function()
		if vim.fn.mode() ~= "c" and vim.fn.getcmdwintype() == "" then
			vim.cmd("silent! checktime")
		end
	end,
})

-- Let me know when a buffer was reloaded from disk.
vim.api.nvim_create_autocmd("FileChangedShellPost", {
	pattern = "*",
	callback = function()
		vim.notify("File changed on disk — buffer reloaded.", vim.log.levels.WARN)
	end,
})

---------------------------------------------
-- Function to delete trailing white space --
---------------------------------------------

local function clean_extra_spaces()
	local save_cursor = vim.api.nvim_win_get_cursor(0)
	local old_query = vim.fn.getreg("/")
	vim.cmd("%s/\\s\\+$//e")
	vim.api.nvim_win_set_cursor(0, save_cursor)
	vim.fn.setreg("/", old_query)
end

vim.api.nvim_create_autocmd("BufWritePre", {
	pattern = {
		"*.js",
		"*.jsx",
		"*.md",
		"*.ts",
		"*.tsx",
		"*.php",
		"*.rb",
		"*.lua",
		"*.erb",
		"*.html",
		"*.css",
		"*.scss",
		"*.json",
	},
	callback = clean_extra_spaces,
})

-- (The "close nvim if NERDTree is the last window" autocmds were removed with
-- NERDTree; nvim-tree handles this itself in lua/plugins/nvim-tree.lua.)
