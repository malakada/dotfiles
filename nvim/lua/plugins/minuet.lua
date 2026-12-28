-- Inline (ghost text) code completion powered by a LOCAL model via Ollama.
-- Fully free + offline, no API key or metered credits. Uses Qwen2.5-Coder in
-- fill-in-the-middle (FIM) mode through Ollama's OpenAI-compatible endpoint.
--
-- Prereqs (one-time):
--   brew install ollama && brew services start ollama
--   ollama pull qwen2.5-coder:14b-base
--   ollama create qwen2.5-coder:14b-fim -f ollama/qwen-coder-14b-fim.Modelfile
--
-- Why the *-fim Modelfile and not the raw -base model: Ollama defaults its
-- context window (num_ctx) to 2048 tokens and the OpenAI-compatible
-- /v1/completions endpoint IGNORES any num_ctx passed in the request body. So
-- without a Modelfile that bakes in num_ctx, our context_window below gets
-- silently truncated to ~2048 tokens and the model only sees ~50-80 lines
-- around the cursor. The Modelfiles live in ../ollama/ (7b + 14b variants).

return {
	"milanglacier/minuet-ai.nvim",
	-- Disabled: Tabby (tabby.lua) is the active inline engine, and two
	-- ghost-text engines can't auto-trigger at once. Flip to `true` to switch
	-- back to local Ollama FIM (and disable tabby.lua).
	enabled = false,
	dependencies = { "nvim-lua/plenary.nvim" },
	event = "InsertEnter",
	config = function()
		require("minuet").setup({
			provider = "openai_fim_compatible",
			-- Keep latency down: single completion, debounced.
			n_completions = 1,
			-- Send up to 8k tokens of surrounding code (matches num_ctx baked
			-- into the *-fim Modelfile). ~75% before the cursor, ~25% after.
			context_window = 8192,
			context_ratio = 0.75,
			throttle = 1500,
			debounce = 600,
			-- A 14b model at 8k context (esp. on a cold load) is slower than the
			-- old 7b/4k setup, so give it more headroom.
			request_timeout = 20,
			provider_options = {
				openai_fim_compatible = {
					-- Ollama needs no key; point api_key at any always-set env
					-- var so minuet's "is the key present?" check passes.
					api_key = "TERM",
					name = "Ollama",
					end_point = "http://localhost:11434/v1/completions",
					model = "qwen2.5-coder:14b-fim",
					optional = {
						max_tokens = 128,
						top_p = 0.9,
					},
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
