-- nvim-mux: Terminal multiplexer plugin for Neovim
-- Single-file implementation with labeling, telescope integration, and custom tabline

local M = {}

-- In-memory storage for terminal labels (bufnr -> label)
M.terminal_labels = {}

-- Configuration
M.config = {
	-- Default keymappings
	mappings = {
		create_terminal = "<leader>tn",
		label_terminal = "<leader>tl",
		select_terminal = "<leader>ts",
		find_in_terminals = "<leader>ft",
	},
	-- Enable custom tabline
	enable_tabline = true,
}

--------------------------------------------------------------------------------
-- Helper Functions
--------------------------------------------------------------------------------

-- Check if a buffer is a terminal
local function is_terminal(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()
	return vim.api.nvim_buf_get_option(bufnr, "buftype") == "terminal"
end

-- Get all terminal buffers
local function get_terminal_buffers()
	local terminals = {}
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if vim.api.nvim_buf_is_valid(bufnr) and is_terminal(bufnr) then
			table.insert(terminals, bufnr)
		end
	end
	return terminals
end

-- Get display name for a buffer (label or default name)
local function get_display_name(bufnr)
	local label = M.terminal_labels[bufnr]
	if label and label ~= "" then
		return string.format("[%s]", label)
	end
	local bufname = vim.api.nvim_buf_get_name(bufnr)
	return bufname ~= "" and vim.fn.fnamemodify(bufname, ":t") or "[No Name]"
end

--------------------------------------------------------------------------------
-- Label Management
--------------------------------------------------------------------------------

-- Set label for a terminal buffer
function M.set_label(bufnr, label)
	bufnr = bufnr or vim.api.nvim_get_current_buf()

	if not is_terminal(bufnr) then
		vim.notify("nvim-mux: Not a terminal buffer", vim.log.levels.WARN)
		return false
	end

	M.terminal_labels[bufnr] = label
	vim.api.nvim_buf_set_var(bufnr, "terminal_label", label)

	-- Trigger tabline/statusline update
	vim.cmd("redrawtabline")

	return true
end

-- Get label for a terminal buffer
function M.get_label(bufnr)
	bufnr = bufnr or vim.api.nvim_get_current_buf()
	return M.terminal_labels[bufnr] or ""
end

-- Cleanup label when terminal is deleted
local function cleanup_label(bufnr)
	M.terminal_labels[bufnr] = nil
end

--------------------------------------------------------------------------------
-- Terminal Creation and Labeling
--------------------------------------------------------------------------------

-- Create a new terminal with an optional label
function M.create_terminal(label)
	-- Prompt for label if not provided
	if not label or label == "" then
		label = vim.fn.input("Terminal label: ")
	end

	-- Create new terminal in current window
	vim.cmd("terminal")
	local bufnr = vim.api.nvim_get_current_buf()

	-- Set label if provided
	if label and label ~= "" then
		M.set_label(bufnr, label)
		vim.notify(string.format('nvim-mux: Created terminal "%s"', label), vim.log.levels.INFO)
	end

	-- Enter insert mode in terminal
	vim.cmd("startinsert")
end

-- Label the current terminal buffer
function M.label_current_terminal()
	local bufnr = vim.api.nvim_get_current_buf()

	if not is_terminal(bufnr) then
		vim.notify("nvim-mux: Not a terminal buffer", vim.log.levels.WARN)
		return
	end

	local current_label = M.get_label(bufnr)
	local prompt = current_label ~= "" and string.format("Terminal label [%s]: ", current_label) or "Terminal label: "

	local label = vim.fn.input(prompt, current_label)

	if label and label ~= "" then
		M.set_label(bufnr, label)
		vim.notify(string.format('nvim-mux: Labeled as "%s"', label), vim.log.levels.INFO)
	end
end

--------------------------------------------------------------------------------
-- Telescope Integration
--------------------------------------------------------------------------------

-- Create a previewer for terminal buffers
local function create_terminal_previewer()
	local previewers = require("telescope.previewers")
	local putils = require("telescope.previewers.utils")

	return previewers.new_buffer_previewer({
		title = "Terminal Preview",
		define_preview = function(self, entry, status)
			-- Get the terminal buffer
			local bufnr = entry.bufnr
			if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
				return
			end

			-- Get all lines from the terminal buffer
			local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)

			-- Set lines in the preview buffer
			vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)

			-- Set syntax highlighting to match terminal if possible
			pcall(vim.api.nvim_buf_set_option, self.state.bufnr, "filetype", "terminal")

			-- Highlight the specific line if provided
			if entry.lnum then
				-- Scroll to and highlight the matching line
				pcall(
					vim.api.nvim_buf_add_highlight,
					self.state.bufnr,
					-1,
					"TelescopePreviewLine",
					entry.lnum - 1,
					0,
					-1
				)
				-- Set cursor to the line
				pcall(vim.api.nvim_win_set_cursor, self.state.winid, { entry.lnum, 0 })
			end
		end,
	})
end

-- Terminal selector picker
function M.telescope_select_terminal()
	local has_telescope, telescope = pcall(require, "telescope")
	if not has_telescope then
		vim.notify("nvim-mux: Telescope not found", vim.log.levels.ERROR)
		return
	end

	local pickers = require("telescope.pickers")
	local finders = require("telescope.finders")
	local conf = require("telescope.config").values
	local actions = require("telescope.actions")
	local action_state = require("telescope.actions.state")

	local terminals = get_terminal_buffers()

	if #terminals == 0 then
		vim.notify("nvim-mux: No terminal buffers found", vim.log.levels.WARN)
		return
	end

	-- Build entries for telescope
	local entries = {}
	for _, bufnr in ipairs(terminals) do
		local label = M.get_label(bufnr)
		local bufname = vim.api.nvim_buf_get_name(bufnr)
		local display = label ~= "" and string.format("[%s] %s", label, bufname) or bufname

		table.insert(entries, {
			bufnr = bufnr,
			display = display,
			ordinal = label ~= "" and (label .. " " .. bufname) or bufname,
		})
	end

	pickers
		.new({}, {
			prompt_title = "Terminal Buffers",
			finder = finders.new_table({
				results = entries,
				entry_maker = function(entry)
					return {
						value = entry,
						display = entry.display,
						ordinal = entry.ordinal,
						bufnr = entry.bufnr,
					}
				end,
			}),
			sorter = conf.generic_sorter({}),
			previewer = create_terminal_previewer(),
			attach_mappings = function(prompt_bufnr, map)
				actions.select_default:replace(function()
					actions.close(prompt_bufnr)
					local selection = action_state.get_selected_entry()
					vim.api.nvim_set_current_buf(selection.bufnr)
					vim.cmd("startinsert")
				end)
				return true
			end,
		})
		:find()
end

-- Find in terminal content picker
function M.telescope_find_in_terminals()
	local has_telescope, telescope = pcall(require, "telescope")
	if not has_telescope then
		vim.notify("nvim-mux: Telescope not found", vim.log.levels.ERROR)
		return
	end

	local pickers = require("telescope.pickers")
	local finders = require("telescope.finders")
	local conf = require("telescope.config").values
	local actions = require("telescope.actions")
	local action_state = require("telescope.actions.state")

	local terminals = get_terminal_buffers()

	if #terminals == 0 then
		vim.notify("nvim-mux: No terminal buffers found", vim.log.levels.WARN)
		return
	end

	-- Collect all lines from all terminal buffers (including scrollback)
	local entries = {}
	for _, bufnr in ipairs(terminals) do
		local label = M.get_label(bufnr)
		local prefix = label ~= "" and string.format("[%s]", label) or string.format("[buf:%d]", bufnr)

		-- Get all lines from the terminal buffer
		local line_count = vim.api.nvim_buf_line_count(bufnr)
		local lines = vim.api.nvim_buf_get_lines(bufnr, 0, line_count, false)

		for lnum, line in ipairs(lines) do
			-- Skip empty lines
			if line and line:match("%S") then
				table.insert(entries, {
					bufnr = bufnr,
					lnum = lnum,
					line = line,
					label = label,
					prefix = prefix,
					display = string.format("%s %s", prefix, line),
					ordinal = string.format("%s %s", label, line),
				})
			end
		end
	end

	if #entries == 0 then
		vim.notify("nvim-mux: No content found in terminal buffers", vim.log.levels.WARN)
		return
	end

	pickers
		.new({}, {
			prompt_title = "Find in Terminals",
			finder = finders.new_table({
				results = entries,
				entry_maker = function(entry)
					return {
						value = entry,
						display = entry.display,
						ordinal = entry.ordinal,
						bufnr = entry.bufnr,
						lnum = entry.lnum,
					}
				end,
			}),
			sorter = conf.generic_sorter({}),
			previewer = create_terminal_previewer(),
			attach_mappings = function(prompt_bufnr, map)
				actions.select_default:replace(function()
					actions.close(prompt_bufnr)
					local selection = action_state.get_selected_entry()
					vim.api.nvim_set_current_buf(selection.bufnr)
					vim.api.nvim_win_set_cursor(0, { selection.lnum, 0 })
				end)
				return true
			end,
		})
		:find()
end

--------------------------------------------------------------------------------
-- Custom Tabline
--------------------------------------------------------------------------------

-- Custom tabline function that displays terminal labels
function M.tabline()
	local s = ""
	local current_tab = vim.fn.tabpagenr()

	for i = 1, vim.fn.tabpagenr("$") do
		-- Get the buffer in this tab
		local buflist = vim.fn.tabpagebuflist(i)
		local winnr = vim.fn.tabpagewinnr(i)
		local bufnr = buflist[winnr]

		-- Highlight
		if i == current_tab then
			s = s .. "%#TabLineSel#"
		else
			s = s .. "%#TabLine#"
		end

		-- Tab number
		s = s .. " " .. i .. " "

		-- Get display name (label or buffer name)
		local name = get_display_name(bufnr)
		s = s .. name .. " "
	end

	-- Fill remaining space
	s = s .. "%#TabLineFill#%T"

	return s
end

--------------------------------------------------------------------------------
-- Setup and Initialization
--------------------------------------------------------------------------------

function M.setup(opts)
	-- Merge user config with defaults
	if opts then
		M.config = vim.tbl_deep_extend("force", M.config, opts)
	end

	-- Set up autocmd for cleanup
	vim.api.nvim_create_autocmd("BufDelete", {
		callback = function(args)
			cleanup_label(args.buf)
		end,
		desc = "nvim-mux: Clean up terminal label on buffer delete",
	})

	-- Set up custom tabline if enabled
	if M.config.enable_tabline then
		vim.opt.tabline = '%!v:lua.require("nvim-mux").tabline()'
	end

	-- Create commands
	vim.api.nvim_create_user_command("TerminalNew", function(cmd_opts)
		M.create_terminal(cmd_opts.args)
	end, { nargs = "?", desc = "Create a new labeled terminal" })

	vim.api.nvim_create_user_command("TerminalLabel", function()
		M.label_current_terminal()
	end, { desc = "Label the current terminal" })

	vim.api.nvim_create_user_command("TerminalSelect", function()
		M.telescope_select_terminal()
	end, { desc = "Select a terminal buffer" })

	vim.api.nvim_create_user_command("TerminalFind", function()
		M.telescope_find_in_terminals()
	end, { desc = "Find in terminal content" })

	-- Set up default keymappings
	local map = vim.keymap.set
	local opts_silent = { silent = true, noremap = true }

	map("n", M.config.mappings.create_terminal, function()
		M.create_terminal()
	end, vim.tbl_extend("force", opts_silent, { desc = "[T]erminal [N]ew" }))

	map("n", M.config.mappings.label_terminal, function()
		M.label_current_terminal()
	end, vim.tbl_extend("force", opts_silent, { desc = "[T]erminal [L]abel" }))

	map("n", M.config.mappings.select_terminal, function()
		M.telescope_select_terminal()
	end, vim.tbl_extend("force", opts_silent, { desc = "[T]erminal [S]elect" }))

	map("n", M.config.mappings.find_in_terminals, function()
		M.telescope_find_in_terminals()
	end, vim.tbl_extend("force", opts_silent, { desc = "[T]erminal [F]ind" }))
end

--------------------------------------------------------------------------------
-- Auto-initialization for single-file installation
--------------------------------------------------------------------------------

-- Register this module in package.loaded so it can be required
-- This allows the plugin to work when placed directly in plugin/ directory
if not package.loaded['nvim-mux'] then
	package.loaded['nvim-mux'] = M
end

-- If this file is loaded directly from the plugin directory (not as a module),
-- automatically initialize it with default settings
if not vim.g.loaded_nvim_mux then
	vim.g.loaded_nvim_mux = 1
	-- Defer setup to ensure Neovim is fully initialized
	vim.schedule(function()
		M.setup()
	end)
end

return M
