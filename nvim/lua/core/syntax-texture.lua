-- Syntax "texture": layers italic / bold and a restrained two-hue (duotone)
-- accent on top of whatever colorscheme is active. Driven by `:FontSetting`.
--
--   :FontSetting subtle    comments + keywords italic, nothing else
--   :FontSetting rich      + functions/types bold, params italic, consts bold
--   :FontSetting maximal   + operators/builtins/self/decorators/namespaces ...
--
-- The duotone accent (cool = keyword family, warm = function family) is applied
-- at every level, since you asked for "both" cursive italics and a 2-hue look.
-- RecMonoCasual's italic is a true cursive, so `italic = true` is what gives the
-- handwritten "second tone" — no extra config needed beyond turning it on.

local M = {}

local LEVELS = { "subtle", "rich", "maximal" }
local DEFAULT = "rich"
local STATE_FILE = vim.fn.stdpath("state") .. "/font_texture"

M.current = DEFAULT

local ITALIC = { italic = true }
local BOLD = { bold = true }
local BOLD_ITALIC = { bold = true, italic = true }

-- Pull the duotone anchors from the live nordic palette so they always match
-- the scheme; fall back to the Nord frost/aurora hexes if it isn't loaded.
local function accents()
	local ok, C = pcall(require, "nordic.colors")
	if ok and C and C.blue2 then
		local warm = type(C.yellow) == "table" and C.yellow.base or C.yellow
		return {
			cool = C.blue2,
			warm = warm or "#EBCB8B",
			-- Comment text lifted off the dim gray, on a faintly darker bg.
			comment_fg = C.gray5 or "#60728A",
			comment_bg = C.black2 or "#222630",
		}
	end
	return {
		cool = "#88C0D0",
		warm = "#EBCB8B",
		comment_fg = "#60728A",
		comment_bg = "#222630",
	}
end

-- Build a group -> attributes map for the given level. Attributes are *merged*
-- onto the colorscheme's existing highlight in M.overlay (fg is preserved unless
-- the duotone layer overrides it), so we only list what we want to add.
local function compute(level)
	local A = accents()
	local spec = {}
	local function add(groups, attrs)
		for _, g in ipairs(groups) do
			spec[g] = vim.tbl_extend("force", spec[g] or {}, attrs)
		end
	end

	-- ── Duotone color layer (all levels) ──────────────────────────────────
	-- Cool hue carries the "keyword" family, warm hue the "function" family.
	-- Everything else keeps Nordic's native colors so it stays restrained.
	add({
		"@keyword",
		"@keyword.function",
		"@keyword.return",
		"@keyword.conditional",
		"@keyword.repeat",
		"@keyword.operator",
		"@keyword.exception",
		"@conditional",
		"@repeat",
		"@exception",
		"Statement",
		"Keyword",
		"Conditional",
		"Repeat",
	}, { fg = A.cool })
	add({
		"@function",
		"@function.call",
		"@function.method",
		"@function.method.call",
		"@constructor",
		"Function",
	}, { fg = A.warm })

	-- Comments (all levels): lift the text a touch and seat it on a slightly
	-- darker background so it reads clearly without being dimmed into the
	-- code. The whole line is one comment group (even luadoc/jsdoc tags), so
	-- the bg tints the comment seamlessly inline — no box, no gaps. TODO/note
	-- groups are intentionally left alone so todo-comments keeps its tags.
	add({ "@comment", "Comment", "@comment.documentation" }, {
		fg = A.comment_fg,
		bg = A.comment_bg,
	})

	-- ── subtle ────────────────────────────────────────────────────────────
	add({ "@comment", "Comment" }, ITALIC)
	add({
		"@keyword",
		"@keyword.function",
		"@keyword.return",
		"@keyword.conditional",
		"@keyword.repeat",
		"@conditional",
		"@repeat",
		"Keyword",
		"Statement",
	}, ITALIC)
	if level == "subtle" then
		return spec
	end

	-- ── rich (adds to subtle) ───────────────────────────────────────────────
	add({
		"@function",
		"@function.call",
		"@function.method",
		"@function.method.call",
		"@constructor",
		"Function",
	}, BOLD)
	add({ "@type", "@type.builtin", "@type.definition", "Type" }, BOLD)
	add({ "@variable.parameter", "@parameter" }, ITALIC)
	add({
		"@boolean",
		"@constant",
		"@constant.builtin",
		"Boolean",
		"Constant",
	}, BOLD)
	if level == "rich" then
		return spec
	end

	-- ── maximal (adds to rich) ──────────────────────────────────────────────
	add({ "@operator", "Operator", "@keyword.operator" }, ITALIC)
	add({ "@function.builtin", "@constant.macro" }, BOLD)
	add({ "@variable.builtin" }, BOLD_ITALIC) -- self / this
	add({ "@attribute", "@attribute.builtin" }, ITALIC) -- decorators
	add({ "@module", "@namespace" }, BOLD_ITALIC)
	add({ "@constructor" }, BOLD_ITALIC)
	add({ "@property", "@field" }, ITALIC)
	add({ "@string.special", "@string.escape" }, ITALIC)
	add({ "@type.qualifier", "@keyword.storage", "StorageClass" }, BOLD_ITALIC)
	add({ "@label" }, ITALIC)
	return spec
end

-- Apply the overlay for `level` on top of the current colorscheme. Reads each
-- group's resolved highlight and merges our attrs so colors/underlines survive.
function M.overlay(level)
	level = level or M.current
	local spec = compute(level)
	for group, attrs in pairs(spec) do
		local cur = vim.api.nvim_get_hl(0, { name = group, link = false }) or {}
		-- Drop the resolved-link bookkeeping fields get_hl may return.
		cur.default = nil
		for k, v in pairs(attrs) do
			cur[k] = v
		end
		vim.api.nvim_set_hl(0, group, cur)
	end
end

local function persist(level)
	local f = io.open(STATE_FILE, "w")
	if f then
		f:write(level)
		f:close()
	end
end

local function load_saved()
	local f = io.open(STATE_FILE, "r")
	if not f then
		return nil
	end
	local s = (f:read("*l") or ""):gsub("%s", "")
	f:close()
	return vim.tbl_contains(LEVELS, s) and s or nil
end

-- Change the level: persist it, then reload the colorscheme so any stale
-- italic/bold from a higher level is cleared before the new overlay is applied.
-- The reload fires ColorScheme, whose autocmd re-runs the overlay for us.
function M.set(level)
	if not vim.tbl_contains(LEVELS, level) then
		vim.notify(
			("FontSetting: unknown level %q (use: %s)"):format(level, table.concat(LEVELS, " | ")),
			vim.log.levels.ERROR
		)
		return
	end
	M.current = level
	persist(level)
	-- Reloading nordic resets highlights to baseline; the ColorScheme autocmd
	-- below then reapplies the overlay. If nordic isn't the active scheme we
	-- just overlay in place.
	if vim.g.colors_name == "nordic" then
		vim.cmd.colorscheme("nordic")
	else
		M.overlay(level)
	end
	vim.notify("FontSetting → " .. level, vim.log.levels.INFO)
end

function M.setup()
	M.current = load_saved() or DEFAULT

	-- Reapply the overlay whenever the colorscheme (re)loads.
	vim.api.nvim_create_autocmd("ColorScheme", {
		group = vim.api.nvim_create_augroup("SyntaxTexture", { clear = true }),
		callback = function()
			M.overlay(M.current)
		end,
	})

	vim.api.nvim_create_user_command("FontSetting", function(opts)
		if opts.args == "" then
			vim.notify(
				("FontSetting is %q (options: %s)"):format(M.current, table.concat(LEVELS, " | ")),
				vim.log.levels.INFO
			)
			return
		end
		M.set(opts.args)
	end, {
		nargs = "?",
		complete = function(arg)
			return vim.tbl_filter(function(l)
				return l:find(arg, 1, true) == 1
			end, LEVELS)
		end,
		desc = "Set syntax texture density: subtle | rich | maximal",
	})
end

return M
