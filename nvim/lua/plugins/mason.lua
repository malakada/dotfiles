-- Easily install and manage LSP servers, DAP servers, linters, and formatters.

return {
	{
		"williamboman/mason.nvim",
		build = ":MasonUpdate",
		opts = {
			-- Formatters / linters / non-LSP tools (LSP servers go in the
			-- mason-lspconfig list below).
			ensure_installed = {
				"markdownlint",
				"shfmt",
				"stylua",
				"yamlfix",
			},
			ui = { border = "single" },
		},
	},
	{
		"williamboman/mason-lspconfig.nvim",
		dependencies = {
			{ "mason.nvim", opts = {} },
			"neovim/nvim-lspconfig",
		},
		event = "VeryLazy",
		opts = {
			-- LSP servers to auto-install. Enabling them happens in
			-- lsp/lspconfig.lua via vim.lsp.enable, so turn the automatic
			-- enabling off here to keep a single source of truth.
			automatic_enable = false,
			ensure_installed = {
				"astro", -- Astro
				"bashls",
				"cssls",
				"emmet_language_server",
				"eslint",
				"html",
				"intelephense", -- PHP / WordPress
				"jsonls",
				"lua_ls",
				"marksman", -- Markdown
				"pyright", -- Python
				"ruby_lsp",
				"stylelint_lsp",
				"tailwindcss",
				"vtsls",
				"vue_ls", -- Vue (works together with vtsls)
				"yamlls",
			},
		},
	},
}
