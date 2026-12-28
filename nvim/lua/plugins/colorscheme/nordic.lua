return {
	"AlexvZyl/nordic.nvim",
	lazy = false,
	priority = 1000,
	opts = {
		-- We drive comments/keywords/etc. ourselves through the FontSetting
		-- texture layer (lua/core/syntax-texture.lua), so keep the scheme's own
		-- styling neutral here and let that module own italic/bold + duotone.
		bold_keywords = false,
		italic_comments = false,
		transparent = { bg = false, float = false },
		bright_border = false,
		reduced_blue = true,
		swap_backgrounds = false,
		cursorline = {
			bold = false,
			bold_number = true,
			theme = "dark",
			blend = 0.85,
		},
		telescope = { style = "flat" },
		ts_context = { dark_background = true },
	},
	config = function(_, opts)
		require("nordic").setup(opts)
		-- The colorscheme itself is applied in lua/core/colorscheme.lua so the
		-- load order (and the FontSetting overlay that follows it) stays in one
		-- place, mirroring how everforest was wired.
	end,
}
