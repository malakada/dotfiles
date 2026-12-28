-- LSP configuration.
--
-- Neovim 0.11 has a built-in LSP client configured with two functions:
--   * vim.lsp.config(name, opts) -- declare/override a server's settings
--   * vim.lsp.enable({ ... })     -- turn servers on (they attach when a
--                                    matching file type is opened)
--
-- nvim-lspconfig now only *ships the defaults* for each server (the command to
-- run, which filetypes it handles, how it finds the project root) under its
-- lsp/ directory. We layer our own settings on top here.
--
-- mason + mason-lspconfig (see mason.lua) handle *installing* the server
-- binaries; this file only configures + enables them.

return {
	"neovim/nvim-lspconfig",
	dependencies = {
		"hrsh7th/cmp-nvim-lsp", -- teaches every server about nvim-cmp's completion capabilities
		"b0o/SchemaStore.nvim", -- JSON schema catalog used by jsonls
		"williamboman/mason-lspconfig.nvim",
	},
	config = function()
		----------------------------------------------------------------------
		-- 1. Diagnostics appearance (the inline errors/warnings)
		----------------------------------------------------------------------
		vim.diagnostic.config({
			virtual_text = true,
			severity_sort = true,
			underline = true,
			float = { border = "single", source = true, max_width = 100 },
			signs = {
				text = {
					[vim.diagnostic.severity.ERROR] = Utils.icons.diagnostics.Error,
					[vim.diagnostic.severity.WARN] = Utils.icons.diagnostics.Warn,
					[vim.diagnostic.severity.HINT] = Utils.icons.diagnostics.Hint,
					[vim.diagnostic.severity.INFO] = Utils.icons.diagnostics.Info,
				},
			},
		})

		-- Hover (K) and signature-help popups are styled/bordered by noice
		-- (see noice.lua). The old vim.lsp.with() handler overrides were removed
		-- because vim.lsp.with() is deprecated in Neovim 0.11.

		----------------------------------------------------------------------
		-- 2. Capabilities every server gets (completion / folding / snippets)
		----------------------------------------------------------------------
		local capabilities = require("cmp_nvim_lsp").default_capabilities()
		capabilities.textDocument.completion.completionItem.snippetSupport = true
		capabilities.textDocument.foldingRange = { dynamicRegistration = false, lineFoldingOnly = true }

		-- "*" is the base config merged into every server below.
		vim.lsp.config("*", { capabilities = capabilities })

		----------------------------------------------------------------------
		-- 3. Per-server overrides (merged over nvim-lspconfig's defaults)
		--    Servers not listed here just use the shipped defaults.
		----------------------------------------------------------------------

		-- Lua (tuned for editing this Neovim config)
		vim.lsp.config("lua_ls", {
			settings = {
				Lua = {
					hint = { enable = true },
					workspace = { checkThirdParty = false },
					telemetry = { enable = false },
					completion = { callSnippet = "Replace" },
					diagnostics = { globals = { "vim", "Utils" } },
					format = {
						enable = true,
						defaultConfig = {
							indent_size = "2",
							tab_width = "2",
							quote_style = "single",
						},
					},
				},
			},
		})

		-- TypeScript / JavaScript (via vtsls)
		local ts_settings = {
			updateImportsOnFileMove = { enabled = "always" },
			format = { enable = false }, -- prettier/eslint handle formatting
			inlayHints = {
				parameterNames = { enabled = "literals" },
				parameterTypes = { enabled = true },
				variableTypes = { enabled = true },
				propertyDeclarationTypes = { enabled = true },
				functionLikeReturnTypes = { enabled = true },
				enumMemberValues = { enabled = true },
			},
		}
		-- The Vue language server ships a TypeScript plugin; vtsls loads it so it
		-- understands <script> blocks inside .vue files (installed by mason).
		local vue_ts_plugin = vim.fn.stdpath("data")
			.. "/mason/packages/vue-language-server/node_modules/@vue/language-server"

		vim.lsp.config("vtsls", {
			-- Also attach to .vue files (hybrid mode alongside vue_ls below).
			filetypes = {
				"javascript",
				"javascriptreact",
				"javascript.jsx",
				"typescript",
				"typescriptreact",
				"typescript.tsx",
				"vue",
			},
			settings = {
				complete_function_calls = true,
				vtsls = {
					autoUseWorkspaceTsdk = true,
					experimental = { completion = { enableServerSideFuzzyMatch = true } },
					tsserver = {
						globalPlugins = {
							{
								name = "@vue/typescript-plugin",
								location = vue_ts_plugin,
								languages = { "vue" },
								configNamespace = "typescript",
								enableForWorkspaceTypeScriptVersions = true,
							},
						},
					},
				},
				javascript = ts_settings,
				typescript = ts_settings,
			},
		})

		-- ESLint (diagnostics + :EslintFixAll; does not format)
		vim.lsp.config("eslint", {
			settings = {
				format = false,
				workingDirectories = { mode = "auto" },
			},
		})

		-- JSON (with the SchemaStore schema catalog)
		vim.lsp.config("jsonls", {
			settings = {
				json = {
					schemas = require("schemastore").json.schemas(),
					validate = { enable = true },
					format = { enable = true },
				},
			},
		})

		-- CSS (stop it complaining about Tailwind's @-rules)
		vim.lsp.config("cssls", {
			settings = { css = { lint = { unknownAtRules = "ignore" } } },
		})

		-- Tailwind: stop it watching/scanning dirs the app writes to at runtime.
		-- The server forks a throwaway `oxide-helper` process every time it
		-- re-scans the project, and a file-watcher event is what triggers a
		-- re-scan. With no excludes it watches the whole tree — including a Rails
		-- app's tmp/, log/, storage/, public/ — which the dev server writes to
		-- constantly, so it re-scanned in a loop and leaked ~100 helper processes
		-- (fans at full tilt). files.exclude REPLACES the server's defaults, so
		-- the .git/node_modules/.hg/.svn entries have to be repeated here.
		vim.lsp.config("tailwindcss", {
			settings = {
				tailwindCSS = {
					files = {
						exclude = {
							"**/.git/**",
							"**/node_modules/**",
							"**/.hg/**",
							"**/.svn/**",
							"**/tmp/**",
							"**/log/**",
							"**/storage/**",
							"**/public/**",
							"**/coverage/**",
							"**/vendor/**",
							"**/.bundle/**",
						},
					},
				},
			},
		})

		-- Bash
		vim.lsp.config("bashls", {
			settings = { bashIde = { shellcheckArguments = { "-e", "SC2086" } } },
		})

		-- Ruby: run rubocop's LSP through Bundler so it uses the project's gem
		vim.lsp.config("rubocop", {
			cmd = { "bundle", "exec", "rubocop", "--lsp" },
		})

		-- Ruby LSP: silence the "Migrations are pending — run them?" popup that
		-- the Rails addon throws up whenever it detects unapplied migrations.
		vim.lsp.config("ruby_lsp", {
			init_options = {
				addonSettings = {
					["Ruby LSP Rails"] = {
						enablePendingMigrationsPrompt = false,
					},
				},
			},
		})

		-- YAML (Rails configs, CI files, etc.). Uses yaml-language-server's own
		-- built-in schema store; keyOrdering=false silences "wrong key order".
		vim.lsp.config("yamlls", {
			settings = {
				yaml = {
					keyOrdering = false,
				},
			},
		})

		-- HTML
		vim.lsp.config("html", {
			init_options = {
				provideFormatter = true,
				embeddedLanguages = { css = true, javascript = true },
			},
		})

		-- PHP / WordPress (intelephense, with WordPress + WooCommerce stubs so
		-- WP core functions resolve). The list below is intelephense's defaults
		-- plus the WordPress ones — replacing `stubs` drops the defaults, so
		-- they have to be repeated here.
		vim.lsp.config("intelephense", {
			settings = {
				intelephense = {
					stubs = {
						"apache", "bcmath", "bz2", "calendar", "com_dotnet", "Core", "ctype",
						"curl", "date", "dba", "dom", "enchant", "exif", "FFI", "fileinfo",
						"filter", "fpm", "ftp", "gd", "gettext", "gmp", "hash", "iconv", "imap",
						"intl", "json", "ldap", "libxml", "mbstring", "meta", "mysqli", "oci8",
						"odbc", "openssl", "pcntl", "pcre", "PDO", "pdo_ibm", "pdo_mysql",
						"pdo_pgsql", "pdo_sqlite", "pgsql", "Phar", "posix", "pspell", "readline",
						"Reflection", "session", "shmop", "SimpleXML", "snmp", "soap", "sockets",
						"sodium", "SPL", "sqlite3", "standard", "superglobals", "sysvmsg",
						"sysvsem", "sysvshm", "tidy", "tokenizer", "xml", "xmlreader", "xmlrpc",
						"xmlwriter", "xsl", "Zend OPcache", "zip", "zlib",
						-- WordPress ecosystem:
						"wordpress", "woocommerce", "acf-pro", "wordpress-globals", "wp-cli",
					},
				},
			},
		})

		----------------------------------------------------------------------
		-- 4. Turn on the servers we use
		----------------------------------------------------------------------
		vim.lsp.enable({
			-- Ruby / Rails
			"ruby_lsp",
			"rubocop",
			-- JS / TS / Vue
			"vtsls",
			"vue_ls",
			"eslint",
			-- Web (markup / styles)
			"html",
			"cssls",
			"stylelint_lsp",
			"tailwindcss",
			"emmet_language_server",
			"astro",
			"theme_check", -- Liquid / Shopify (needs theme-check-language-server on PATH)
			-- Data / docs
			"jsonls",
			"yamlls",
			"marksman", -- Markdown
			-- Other languages
			"pyright", -- Python
			"intelephense", -- PHP / WordPress
			"lua_ls",
		})

		----------------------------------------------------------------------
		-- 5. Buffer-local keymaps, set when a server attaches to a buffer
		----------------------------------------------------------------------
		vim.api.nvim_create_autocmd("LspAttach", {
			callback = function(args)
				local buf = args.buf
				local function map(lhs, rhs, desc)
					vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
				end

				-- Neovim 0.11 already provides these defaults out of the box:
				--   K = hover, grn = rename, gra = code action, grr = references,
				--   gri = implementation, grt = type definition, [d / ]d = prev/next
				--   diagnostic. fzf-lua (<leader>f*) and Trouble (<leader>x*) add pickers.
				-- We just add the "go to definition" pair that isn't a default:
				map("gd", vim.lsp.buf.definition, "Goto definition")
				map("gD", vim.lsp.buf.declaration, "Goto declaration")

				local client = vim.lsp.get_client_by_id(args.data.client_id)
				if not client then
					return
				end

				-- vtsls (TypeScript) extras
				if client.name == "vtsls" then
					local function code_action(only, desc)
						map("<leader>t" .. only.key, function()
							vim.lsp.buf.code_action({
								apply = true,
								context = { only = { only.id }, diagnostics = {} },
							})
						end, "typescript: " .. desc)
					end
					map("<leader>tD", function()
						local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
						Utils.lsp.execute({
							command = "typescript.goToSourceDefinition",
							arguments = { params.textDocument.uri, params.position },
							open = true,
						})
					end, "typescript: Go to source definition")
					map("<leader>tr", function()
						Utils.lsp.execute({
							command = "typescript.findAllFileReferences",
							arguments = { vim.uri_from_bufnr(0) },
							open = true,
						})
					end, "typescript: Find all file references")
					map("<leader>tt", function()
						Utils.lsp.execute({ command = "typescript.selectTypeScriptVersion" })
					end, "typescript: Select TypeScript version")
					code_action({ key = "o", id = "source.organizeImports" }, "Organize imports")
					code_action({ key = "a", id = "source.addMissingImports.ts" }, "Add missing imports")
					code_action({ key = "R", id = "source.removeUnused.ts" }, "Remove unused imports")
					code_action({ key = "f", id = "source.fixAll.ts" }, "Fix all")
				end

				-- ESLint: fix every fixable problem in the buffer
				if client.name == "eslint" then
					map("<leader>ef", "<cmd>EslintFixAll<cr>", "eslint: Fix all")
				end
			end,
		})

		-- Inspect the LSP client(s) attached to the current buffer.
		vim.keymap.set("n", "<leader>lc", function()
			Utils.fzf.inspect_lsp_client()
		end, { desc = "Inspect LSP client configuration" })
	end,
}
