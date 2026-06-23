--------------------
-- Basic settings --
--------------------

-- Set the leader key
vim.g.mapleader = ","

-- Silence nvim-lspconfig's "require('lspconfig') framework is deprecated" notice.
-- It fires from tailwind-tools (and our own LSP setup) during early startup,
-- before noice loads, so it can't be routed away there. The classic API still
-- works until nvim-lspconfig v3.0.0. Other deprecation warnings are untouched.
local orig_deprecate = vim.deprecate
vim.deprecate = function(name, alternative, version, plugin, backtrace)
	local haystack = table.concat({ name or "", alternative or "", plugin or "" }, " "):lower()
	if haystack:find("lspconfig") then
		return
	end
	return orig_deprecate(name, alternative, version, plugin, backtrace)
end
