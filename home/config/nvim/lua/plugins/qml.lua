-- QML (Quickshell widgets): language server and syntax highlighting.
-- qmlls comes with Neovim's own PATH (home/dev.nix), not from Mason.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        qmlls = { mason = false },
      },
    },
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { ensure_installed = { "qmljs" } },
  },
}
