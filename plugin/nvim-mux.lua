-- nvim-mux: Terminal multiplexer plugin for Neovim
-- Bootstrap file that loads the main module

if vim.g.loaded_nvim_mux then
  return
end
vim.g.loaded_nvim_mux = 1

-- Load the main module
require('nvim-mux').setup()
