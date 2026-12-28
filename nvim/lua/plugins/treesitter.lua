-- nvim-treesitter `main` branch (the rewrite, required for nvim 0.11+/0.12).
-- Unlike `master`, `main` provides no `highlight`/`indent`/`incremental_selection`
-- modules: highlighting is started per-buffer with `vim.treesitter.start()`, and
-- parsers install via `require("nvim-treesitter").install()` using the system
-- `tree-sitter` CLI + a C compiler. Parsers live in stdpath("data")/site/parser.
local ensure = {
	"astro",
	"bash",
	"comment",
	"css",
	"diff",
	"embedded_template", -- ERB (Rails views)
	"git_config",
	"git_rebase",
	"gitattributes",
	"gitcommit",
	"gitignore",
	"gpg",
	"html",
	"http",
	"javascript",
	"jsdoc",
	"json",
	"liquid", -- Shopify themes
	"lua",
	"luadoc",
	"markdown",
	"markdown_inline",
	"php",
	"python",
	"regex",
	"ruby",
	"scss",
	"sql",
	"tmux",
	"toml",
	"tsx",
	"typescript",
	"vim",
	"vimdoc",
	"vue",
	"yaml",
	"xml",
}

return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false, -- `main` does not support lazy-loading
	build = ":TSUpdate",
	dependencies = {
		{ "windwp/nvim-ts-autotag", opts = {} },
	},
	init = function()
		-- Treesitter-based folding (provided by Neovim core).
		vim.opt.foldenable = false
		vim.opt.foldmethod = "expr"
		vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"
	end,
	config = function()
		local ts = require("nvim-treesitter")
		ts.setup({
			install_dir = vim.fn.stdpath("data") .. "/site",
		})

		-- Filetype → parser mappings that aren't Neovim defaults.
		vim.treesitter.language.register("embedded_template", { "eruby" })
		vim.treesitter.language.register("tsx", { "typescriptreact", "javascriptreact" })

		-- Keep our parser set installed / up to date (async; no-op if present).
		ts.install(ensure)

		local uv = vim.uv or vim.loop
		local max_filesize = 100 * 1024 -- 100 KB, mirrors the old highlight guard

		-- Cache the set of installable parsers so the auto-install fallback only
		-- fires for real languages (not plugin UI buffers like snacks_notif /
		-- fidget, which would otherwise spam "unsupported language" warnings).
		local installable
		local function can_install(lang)
			if not installable then
				installable = {}
				local ok, list = pcall(ts.get_available)
				if ok then
					for _, l in ipairs(list) do
						installable[l] = true
					end
				end
			end
			return installable[lang] == true
		end

		-- Start highlighting per buffer, and lazily install a missing parser the
		-- first time its filetype is opened (mirrors the old `auto_install`).
		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("TreesitterStart", { clear = true }),
			callback = function(ev)
				local ft = ev.match
				if ft == "" then
					return
				end

				local fname = vim.api.nvim_buf_get_name(ev.buf)
				local ok, stats = pcall(uv.fs_stat, fname)
				if ok and stats and stats.size > max_filesize then
					return
				end

				local lang = vim.treesitter.language.get_lang(ft) or ft
				-- Try to start; if the parser isn't installed yet but is a real
				-- installable language, fetch it and start once it finishes.
				if not pcall(vim.treesitter.start, ev.buf, lang) and can_install(lang) then
					pcall(function()
						ts.install({ lang }):await(function()
							if vim.api.nvim_buf_is_valid(ev.buf) then
								pcall(vim.treesitter.start, ev.buf, lang)
							end
						end)
					end)
				end
			end,
		})
	end,
}
