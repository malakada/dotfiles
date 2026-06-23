-- Inline (ghost text) code completion powered by Claude.
-- Replaces github/copilot.vim. Requires ANTHROPIC_API_KEY in the environment
-- (the same key Avante uses).

return {
	"milanglacier/minuet-ai.nvim",
	dependencies = { "nvim-lua/plenary.nvim" },
	event = "InsertEnter",
	config = function()
		require("minuet").setup({
			provider = "claude",
			-- Keep latency/cost down: small completions, debounced.
			n_completions = 1,
			context_window = 4096,
			throttle = 1500,
			debounce = 600,
			request_timeout = 4,
			provider_options = {
				claude = {
					-- Haiku is fast + cheap, ideal for high-frequency inline completion.
					model = "claude-haiku-4-5-20251001",
					max_tokens = 512,
				},
			},
			virtualtext = {
				-- Show ghost text in every filetype, Copilot-style.
				auto_trigger_ft = { "*" },
				keymap = {
					-- Accept is on <C-Space>, NOT <Tab>: Tab stays free for normal
					-- indentation and snippet jumps (important when hand-writing
					-- Ruby). minuet clears the ghost text the moment you type, so
					-- a "double-tap Tab" can't work — the first Tab dismisses it.
					accept = "<C-Space>",
					accept_line = "<M-l>",
					next = "<M-]>",
					prev = "<M-[>",
					dismiss = "<C-]>",
				},
			},
		})
	end,
}
