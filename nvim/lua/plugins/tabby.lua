-- Repository-context-aware inline completion via self-hosted Tabby (TabbyML).
-- Follows the official vim setup:
--   https://tabby.tabbyml.com/docs/extensions/installation/vim/
-- Server endpoint + auth token live in ~/.tabby-client/agent/config.toml.
--
-- ONE deviation from the docs, and it's required on this machine: the agent is
-- launched under Node 22, not the bare `npx`. The default Node here is v26,
-- whose bundled undici (experimental EnvHttpProxyAgent) breaks tabby-agent's
-- localhost fetch — every health check fails silently and no ghost text ever
-- appears. `g:tabby_agent_start_command` is the documented knob; we just point
-- it at a known-good runtime (falls back to `npx` if no nvm v22 is present).
return {
	"TabbyML/vim-tabby",
	lazy = false,
	dependencies = { "neovim/nvim-lspconfig" },
	init = function()
		local cmd = { "npx", "tabby-agent", "--stdio" }
		local node = vim.fn.glob("~/.nvm/versions/node/v22.*/bin/node", false, true)[1]
		local js = "/opt/homebrew/lib/node_modules/tabby-agent/dist/node/index.js"
		if node and vim.fn.filereadable(js) == 1 then
			cmd = { node, js, "--stdio" }
		end
		vim.g.tabby_agent_start_command = cmd
		vim.g.tabby_inline_completion_trigger = "auto"
		-- Accept on <C-Space>, not the default <Tab> — Tab stays free for
		-- indentation and snippet jumps (matters when hand-writing Ruby).
		vim.g.tabby_inline_completion_keybinding_accept = "<C-Space>"
	end,
}
