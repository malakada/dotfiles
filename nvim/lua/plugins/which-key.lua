return {
	"folke/which-key.nvim",
	init = function()
		vim.opt.timeout = true
		vim.opt.timeoutlen = 300
	end,
	event = "VeryLazy",
	opts = {
		-- preset = "modern",
		icons = {
			separator = ":",
			rules = false,
		},
		spec = {
			{ "<leader>f", group = "find" },
			{ "<leader>q", group = "quit" },
			{ "<leader>s", group = "search" },
			{ "<leader>t", group = "test/toggle" },
			{ "<leader>w", group = "windows" },
			{ "[", group = "prev" },
			{ "]", group = "next" },
			-- NOTE: don't register a bare "g" group — which-key turns it into a
			-- wait-trigger that swallows a pending count, so `43gg` (and visual
			-- `V` + `43gg`) lands at the top of the file instead of line 43.
			{ "z", group = "folds/jumps/spelling" },
		},
	},
}
