-- Switch iTerm2 to a dedicated "nvim" profile (RecMonoCasual Nerd Font) while
-- nvim is open, and restore the previous profile on exit. This is how we get
-- the font *only* inside nvim without touching the rest of iTerm: the font
-- lives on the "nvim" dynamic profile (see
-- ~/Library/Application Support/iTerm2/DynamicProfiles/nvim.json) and we flip
-- to it with iTerm's OSC 1337 SetProfile escape code.

local M = {}

local NVIM_PROFILE = "nvim"

-- Only do this inside iTerm. (vim.env.TERM_PROGRAM is set by iTerm itself.)
local function in_iterm()
	return vim.env.TERM_PROGRAM == "iTerm.app"
end

-- Remember the profile we started in so we can restore it. If nvim was somehow
-- launched while already on the nvim profile, fall back to Default so we don't
-- "restore" into the nvim profile forever.
local original = vim.env.ITERM_PROFILE or "Default"
if original == NVIM_PROFILE then
	original = "Default"
end

-- Write a raw escape sequence to the controlling terminal. /dev/tty is the
-- reliable target (stdout can be redirected/buffered). When inside tmux we have
-- to wrap the sequence in tmux's passthrough and double every ESC.
local function emit(seq)
	if vim.env.TMUX and vim.env.TMUX ~= "" then
		seq = "\27Ptmux;" .. seq:gsub("\27", "\27\27") .. "\27\\"
	end
	local tty = io.open("/dev/tty", "w")
	if tty then
		tty:write(seq)
		tty:close()
	else
		io.stdout:write(seq)
	end
end

local function set_profile(name)
	emit("\27]1337;SetProfile=" .. name .. "\7")
end

function M.setup()
	if not in_iterm() then
		return
	end

	local grp = vim.api.nvim_create_augroup("ItermNvimProfile", { clear = true })

	-- Enter the nvim profile when nvim starts or comes back from a suspend.
	vim.api.nvim_create_autocmd({ "VimEnter", "VimResume" }, {
		group = grp,
		callback = function()
			set_profile(NVIM_PROFILE)
		end,
	})

	-- Restore the original profile on quit or when backgrounding with <C-z>.
	vim.api.nvim_create_autocmd({ "VimLeavePre", "VimSuspend" }, {
		group = grp,
		callback = function()
			set_profile(original)
		end,
	})
end

return M
