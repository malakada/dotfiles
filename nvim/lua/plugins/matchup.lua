return {
  -- Treesitter-native replacement for valloric/matchtagalways.
  -- Highlights matching HTML/XML tags (and other delimiters) with no python dependency.
  "andymass/vim-matchup",
  event = "BufReadPost",
  init = function()
    -- show matching pair via a highlight rather than an offscreen popup
    vim.g.matchup_matchparen_offscreen = { method = "popup" }
  end,
}
