local M = {}

local TTL_MS = 2000
local roots = {}
local sets = {}

local function root_of(dir)
	if roots[dir] == nil then
		roots[dir] = vim.fs.root(dir, ".git") or false
	end
	return roots[dir]
end

local function ignored_set(root)
	local cached = sets[root]
	local now = vim.uv.now()
	if cached and now - cached.at < TTL_MS then
		return cached.set
	end

	local set = {}
	local result = vim.system({
		"git", "-C", root, "ls-files", "-z", "--others", "--ignored", "--exclude-standard", "--directory",
	}):wait()
	if result.code == 0 then
		for rel in (result.stdout or ""):gmatch("[^%z]+") do
			set[root .. "/" .. rel:gsub("/$", "")] = true
		end
	end

	sets[root] = { at = now, set = set }
	return set
end

---@param path string absolute path
---@return boolean
function M.hide(path)
	local root = root_of(vim.fs.dirname(path))
	if not root or not ignored_set(root)[path] then
		return false
	end
	local is_dotfile = vim.fs.basename(path):sub(1, 1) == "."
	return not (is_dotfile and vim.fn.isdirectory(path) == 0)
end

M.files_cmd = table.concat({
	"if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then",
	"{ git ls-files --cached --others --exclude-standard;",
	"git ls-files --others --ignored --exclude-standard --directory",
	"| awk '/\\/$/ { d[++n] = $0; next } { for (i = 1; i <= n; i++) if (index($0, d[i]) == 1) next }",
	"/(^|\\/)\\.[^\\/]+$/'; } | sort -u;",
	"else fd --type f --type l --hidden --exclude .git; fi",
}, " ")

return M
