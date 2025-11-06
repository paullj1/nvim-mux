# nvim-mux

A lightweight Neovim plugin that turns terminal buffers into a powerful multiplexer with labeling, fuzzy finding, and custom tab titles.

## Features

- **Terminal Labeling**: Assign meaningful names to terminal buffers for easy identification
- **Telescope Integration**:
  - Fuzzy find and switch between terminal buffers by label
  - Search through all terminal content (including scrollback history)
  - **Live Preview**: Preview terminal buffer content in the right panel as you browse
- **Custom Tab Titles**: Tab line displays terminal labels instead of generic `term://zsh:pid`
- **Simple Commands**: Intuitive keybindings for all operations
- **Single File**: Minimal, lightweight implementation in a single Lua file

## Requirements

- Neovim >= 0.7.0
- [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim) (for fuzzy finding features)

## Installation

### Simple Installation (Single File)

Since nvim-mux is a single-file plugin, you can install it without any plugin manager:

1. **Copy the main plugin file to your Neovim plugin directory:**

   ```bash
   # Create the plugin directory if it doesn't exist
   mkdir -p ~/.config/nvim/plugin

   # Copy the lua file
   cp /home/user/Documents/nvim-mux/lua/nvim-mux.lua ~/.config/nvim/plugin/nvim-mux.lua
   ```

2. **Ensure you have telescope.nvim installed** (via your plugin manager of choice).

3. **Restart Neovim** - the plugin will load and initialize automatically with default settings.

That's it! No configuration needed. The plugin will automatically:
- Set up all commands (`:TerminalNew`, `:TerminalLabel`, etc.)
- Configure default keybindings (`<leader>tn`, `<leader>tl`, `<leader>ts`, `<leader>ft`)
- Enable the custom tabline

**Optional Customization:** If you want to customize settings, you can add this to your `init.lua` (place it after your plugin manager setup to ensure it runs after the plugin loads):

```lua
-- Wait for the plugin to load, then reconfigure
vim.schedule(function()
  require('nvim-mux').setup({
    mappings = {
      create_terminal = '<leader>tn',
      label_terminal = '<leader>tl',
      select_terminal = '<leader>ts',
      find_in_terminals = '<leader>ft',
    },
    enable_tabline = true,
  })
end)
```

### Using [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  'paullj1/nvim-mux',
  dependencies = {
    'nvim-telescope/telescope.nvim',
  },
  config = function()
    -- Plugin loads automatically with default settings
  end,
}
```

### Using [packer.nvim](https://github.com/wbthomason/packer.nvim)

```lua
use {
  'paullj1/nvim-mux',
  requires = { 'nvim-telescope/telescope.nvim' },
}
```

### Using vim-plug

```vim
Plug 'paullj1/nvim-mux'  " Update this path
Plug 'nvim-telescope/telescope.nvim'
```

## Usage

### Default Keybindings

All keybindings use convenient leader key combinations:

| Keybinding | Command | Description |
|------------|---------|-------------|
| `<leader>tn` | `:TerminalNew` | **[T]erminal [N]ew** - Create a new labeled terminal |
| `<leader>tl` | `:TerminalLabel` | **[T]erminal [L]abel** - Label the current terminal |
| `<leader>ts` | `:TerminalSelect` | **[T]erminal [S]elect** - Fuzzy find and switch to a terminal |
| `<leader>ft` | `:TerminalFind` | **[F]ind in [T]erminals** - Search through all terminal content |

### Commands

#### `:TerminalNew [label]`

Create a new terminal buffer with an optional label.

```vim
:TerminalNew dev-server
:TerminalNew            " Prompts for label interactively
```

#### `:TerminalLabel`

Label the current terminal buffer. If already labeled, allows you to update the label.

```vim
:TerminalLabel
```

#### `:TerminalSelect`

Open a Telescope picker showing all terminal buffers with their labels. Select one to switch to it.

#### `:TerminalFind`

Open a Telescope picker to search through the content of all terminal buffers (including full scrollback history). Matches against both terminal labels and content.

### Preview Window

Both `:TerminalSelect` and `:TerminalFind` include a live preview panel that shows the terminal buffer content as you browse through results:

- **Terminal Select**: Shows the full terminal buffer content in the preview
- **Terminal Find**: Shows the terminal buffer content with the matching line highlighted and centered

The preview automatically adjusts based on available screen space - when there's enough room, the preview appears on the right side of the telescope picker.

### Workflow Example

1. **Create labeled terminals:**
   ```
   <leader>tn → Enter "frontend" → Terminal created
   <leader>tn → Enter "backend" → Terminal created
   <leader>tn → Enter "database" → Terminal created
   ```

2. **Switch between terminals:**
   ```
   <leader>ts → Type "front" → Select frontend terminal
   ```

3. **Search terminal output:**
   ```
   <leader>ft → Type "error" → Find all errors across all terminals
   ```

4. **Label existing terminal:**
   ```
   <leader>tl → Enter "logs" → Current terminal labeled as "logs"
   ```

## Configuration

You can customize the plugin by passing options to the setup function:

```lua
require('nvim-mux').setup({
  -- Custom keybindings
  mappings = {
    create_terminal = '<leader>tn',
    label_terminal = '<leader>tl',
    select_terminal = '<leader>ts',
    find_in_terminals = '<leader>tf',
  },

  -- Enable/disable custom tabline
  enable_tabline = true,
})
```

### Disabling Default Keybindings

If you want to set your own keybindings:

```lua
require('nvim-mux').setup({
  mappings = {
    create_terminal = '',  -- Disable default binding
    label_terminal = '',
    select_terminal = '',
    find_in_terminals = '',
  },
})

-- Set your own mappings
vim.keymap.set('n', '<C-t>', require('nvim-mux').create_terminal)
vim.keymap.set('n', '<leader>tl', require('nvim-mux').label_current_terminal)
-- etc.
```

### Using Custom Tabline Plugins

If you use a tabline plugin (like `bufferline.nvim`), you may want to disable nvim-mux's tabline:

```lua
require('nvim-mux').setup({
  enable_tabline = false,
})
```

Then integrate labels into your tabline plugin by calling `require('nvim-mux').get_label(bufnr)`.

## How It Works

### Label Storage

Labels are stored in-memory for the current Neovim session. They are not persisted across restarts. This keeps the implementation simple and fast.

### Terminal Content Search

When you use `<leader>tf`, the plugin:
1. Collects all terminal buffers
2. Reads all lines from each terminal (including scrollback history)
3. Creates searchable entries with format: `[label] content`
4. Opens Telescope for fuzzy searching
5. Jumps to the selected line when you press Enter

### Tab Titles

The custom tabline function checks each tab's current buffer:
- If it's a terminal with a label: shows `[label]`
- Otherwise: shows the default buffer name

## Troubleshooting

### Telescope not found

Make sure telescope.nvim is installed and loaded before nvim-mux:

```lua
-- In lazy.nvim, use dependencies
{
  'paullj1/nvim-mux',
  dependencies = { 'nvim-telescope/telescope.nvim' },
}
```

### Labels not showing in tabs

Check if another plugin is overriding the tabline. You may need to disable nvim-mux's tabline and integrate manually:

```lua
require('nvim-mux').setup({ enable_tabline = false })
```

### Keybindings not working

Check for conflicts with other plugins. You can customize the keybindings in setup or disable them entirely and set your own.

## License

MIT

## Contributing

This is a single-file plugin designed for simplicity. Feel free to fork and modify for your needs!
