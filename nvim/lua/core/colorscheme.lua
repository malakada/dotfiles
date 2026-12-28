-- Force dark mode (vim-lumen, which auto-switched dark/light, was removed)
vim.o.background = "dark"
vim.opt.termguicolors = true

-- Register the syntax-texture overlay (italic/bold + duotone via :FontSetting)
-- and the iTerm font profile switcher BEFORE applying the colorscheme, so the
-- overlay's ColorScheme autocmd fires on this first load.
require("core.syntax-texture").setup()
require("core.iterm-profile").setup()

-- Bump the Visual selection background. Nordic's default is a muddy blend of
-- gray2 (#3B4252) into the editor bg (see nordic groups/native.lua Visual +
-- colors/init.lua bg_visual), which is nearly invisible when selecting with V.
-- #4C566A is the canonical Nord selection color and stands out clearly. Wrapped
-- in a ColorScheme autocmd (registered before the scheme is applied below) so it
-- re-applies on the initial load, on :FontSetting reloads, and any re-colorscheme.
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("SelectionContrast", { clear = true }),
	callback = function()
		vim.api.nvim_set_hl(0, "Visual", { bg = "#4C566A" })
		vim.api.nvim_set_hl(0, "VisualNOS", { bg = "#4C566A" })
	end,
})

-- Set the colorscheme
vim.cmd("colorscheme nordic")
