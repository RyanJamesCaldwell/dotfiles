-- Set <space> as the leader key
-- See `:help mapleader`
--  NOTE: Must happen before plugins are loaded (otherwise wrong leader will be used)
vim.g.mapleader = " "
vim.g.maplocalleader = " "

local orig = vim.lsp.util.open_floating_preview
---@diagnostic disable-next-line: duplicate-set-field
vim.lsp.util.open_floating_preview = function(contents, syntax, opts, ...)
	opts = opts or {}
	opts.enter = false
	opts.focusable = false
	opts.border = opts.border or "rounded"
	return orig(contents, syntax, opts, ...)
end

-- Set to true if you have a Nerd Font installed and selected in the terminal
vim.g.have_nerd_font = true

-- [[ Setting options ]]
-- See `:help vim.o`
-- NOTE: You can change these options as you wish!
--  For more options, you can see `:help option-list`

-- Make line numbers default
vim.o.number = true
-- You can also add relative line numbers, to help with jumping.
--  Experiment for yourself to see if you like it!
-- vim.o.relativenumber = true

-- Enable mouse mode, can be useful for resizing splits for example!
vim.o.mouse = "a"

-- Don't show the mode, since it's already in the status line
vim.o.showmode = false

-- Sync clipboard between OS and Neovim.
--  Schedule the setting after `UiEnter` because it can increase startup-time.
--  Remove this option if you want your OS clipboard to remain independent.
--  See `:help 'clipboard'`
vim.schedule(function()
	vim.o.clipboard = "unnamedplus"
end)

-- Enable break indent
vim.o.breakindent = true

-- Save undo history
vim.o.undofile = true

-- Case-insensitive searching UNLESS \C or one or more capital letters in the search term
vim.o.ignorecase = true
vim.o.smartcase = true

-- Keep signcolumn on by default
vim.o.signcolumn = "yes"

-- Decrease update time (increased to reduce LSP overhead)
vim.o.updatetime = 3000

-- Decrease mapped sequence wait time
vim.o.timeoutlen = 300

-- Configure how new splits should be opened
vim.o.splitright = true
vim.o.splitbelow = true

-- Sets how neovim will display certain whitespace characters in the editor.
--  See `:help 'list'`
--  and `:help 'listchars'`
--
--  Notice listchars is set using `vim.opt` instead of `vim.o`.
--  It is very similar to `vim.o` but offers an interface for conveniently interacting with tables.
--   See `:help lua-options`
--   and `:help lua-options-guide`
vim.o.list = true
vim.opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }

-- Preview substitutions live, as you type!
vim.o.inccommand = "split"

-- Show which line your cursor is on
vim.o.cursorline = true

-- Minimal number of screen lines to keep above and below the cursor.
vim.o.scrolloff = 10

-- if performing an operation that would fail due to unsaved changes in the buffer (like `:q`),
-- instead raise a dialog asking if you wish to save the current file(s)
-- See `:help 'confirm'`
vim.o.confirm = true
vim.o.wrap = true
vim.o.linebreak = true
vim.o.swapfile = false -- No swap files
vim.o.backup = false -- No backup files

-- [[ Basic Keymaps ]]
--  See `:help vim.keymap.set()`

-- Clear highlights on search when pressing <Esc> in normal mode
--  See `:help hlsearch`
vim.keymap.set("n", "<Esc>", "<cmd>nohlsearch<CR>")

-- Diagnostic keymaps
vim.keymap.set("n", "<leader>q", vim.diagnostic.setloclist, { desc = "Open diagnostic [Q]uickfix list" })

-- Split window shortcuts
vim.keymap.set("n", "<leader>-", "<cmd>split<cr>", { desc = "Horizontal split" })
vim.keymap.set("n", "<leader>|", "<cmd>vsplit<cr>", { desc = "Vertical split" })

-- Exit terminal mode in the builtin terminal with a shortcut that is a bit easier
-- for people to discover. Otherwise, you normally need to press <C-\><C-n>, which
-- is not what someone will guess without a bit more experience.
--
-- NOTE: This won't work in all terminal emulators/tmux/etc. Try your own mapping
-- or just use <C-\><C-n> to exit terminal mode
vim.keymap.set("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

-- TIP: Disable arrow keys in normal mode
-- vim.keymap.set('n', '<left>', '<cmd>echo "Use h to move!!"<CR>')
-- vim.keymap.set('n', '<right>', '<cmd>echo "Use l to move!!"<CR>')
-- vim.keymap.set('n', '<up>', '<cmd>echo "Use k to move!!"<CR>')
-- vim.keymap.set('n', '<down>', '<cmd>echo "Use j to move!!"<CR>')

-- Keybinds to make split navigation easier.
--  Use CTRL+<hjkl> to switch between windows
--
--  See `:help wincmd` for a list of all window commands
vim.keymap.set("n", "<C-h>", "<C-w><C-h>", { desc = "Move focus to the left window" })
vim.keymap.set("n", "<C-l>", "<C-w><C-l>", { desc = "Move focus to the right window" })
vim.keymap.set("n", "<C-j>", "<C-w><C-j>", { desc = "Move focus to the lower window" })
vim.keymap.set("n", "<C-k>", "<C-w><C-k>", { desc = "Move focus to the upper window" })

-- Smart buffer delete function
local function smart_buffer_delete(force)
	local current_buf = vim.api.nvim_get_current_buf()
	local buffers = vim.fn.getbufinfo({ buflisted = 1 })

	-- If this is the only buffer, just delete it and let vim handle it naturally
	if #buffers <= 1 then
		local cmd = force and "bdelete!" or "bdelete"
		pcall(vim.cmd, cmd .. " " .. current_buf)
	else
		-- Switch to previous buffer first
		vim.cmd("bprevious")
		-- Now delete the original buffer
		local cmd = force and "bdelete!" or "bdelete"
		pcall(vim.cmd, cmd .. " " .. current_buf)
	end
end

-- Buffer management keymaps
vim.keymap.set("n", "<leader>bd", function()
	smart_buffer_delete(false)
end, { desc = "[B]uffer [D]elete" })
vim.keymap.set("n", "<leader>bD", function()
	smart_buffer_delete(true)
end, { desc = "[B]uffer [D]elete (force)" })
vim.keymap.set("n", "<leader>bn", "<cmd>bnext<cr>", { desc = "[B]uffer [N]ext" })
vim.keymap.set("n", "<leader>bp", "<cmd>bprevious<cr>", { desc = "[B]uffer [P]revious" })
for i = 1, 9 do
	vim.keymap.set("n", "<leader>" .. i, "<cmd>BufferLineGoToBuffer " .. i .. "<cr>", {
		desc = "Go to buffer " .. i,
	})
end
vim.keymap.set("n", "<leader>bl", "<cmd>BufferLineCloseLeft<cr>", { desc = "[B]uffer close all to the [L]eft" })
vim.keymap.set("n", "<leader>br", "<cmd>BufferLineCloseRight<cr>", { desc = "[B]uffer close all to the [R]ight" })
vim.keymap.set("n", "<leader>bo", "<cmd>BufferLineCloseOthers<cr>", { desc = "[B]uffer close all [O]thers" })
vim.keymap.set("n", "<leader>bh", "<cmd>BufferLineMovePrev<cr>", { desc = "[B]uffer move left ([H])" })
vim.keymap.set("n", "<leader>bl", "<cmd>BufferLineMoveNext<cr>", { desc = "[B]uffer move right ([L])" })
vim.keymap.set("n", "<leader>bp", "<cmd>BufferLineTogglePin<cr>", { desc = "[B]uffer toggle [P]in" })

-- Direct buffer access by ordinal position
for i = 1, 9 do
	vim.keymap.set("n", "<leader>" .. i, "<cmd>BufferLineGoToBuffer " .. i .. "<cr>", { desc = "Go to buffer " .. i })
end

-- File explorer
vim.keymap.set("n", "<leader>e", function()
	Snacks.explorer()
end, { desc = "Toggle file [E]xplorer" })
vim.keymap.set("n", "<leader>E", function()
	Snacks.explorer.reveal()
end, { desc = "Reveal current file in [E]xplorer" })

-- Terminal
vim.keymap.set("n", "<leader>ft", "<cmd>ToggleTerm<cr>", { desc = "[F]loating [T]erminal" })
vim.keymap.set("n", "<C-/>", "<cmd>ToggleTerm<cr>", { desc = "Toggle terminal" })
vim.keymap.set("t", "<C-/>", "<cmd>ToggleTerm<cr>", { desc = "Toggle terminal" })

-- Better indenting (stay in visual mode)
vim.keymap.set("v", "<", "<gv", { desc = "Unindent" })
vim.keymap.set("v", ">", ">gv", { desc = "Indent" })

-- Format JSON with jq
vim.keymap.set("n", "<leader>jq", ":%!jq .<CR>", { desc = "Format [J]SON with [jq]" })

-- Quit keymaps
vim.keymap.set("n", "<leader>qq", "<cmd>qa<cr>", { desc = "[Q]uit all" })
vim.keymap.set("n", "<leader>qQ", "<cmd>qa!<cr>", { desc = "[Q]uit all (force)" })

-- NOTE: Some terminals have colliding keymaps or are not able to send distinct keycodes
-- vim.keymap.set("n", "<C-S-h>", "<C-w>H", { desc = "Move window to the left" })
-- vim.keymap.set("n", "<C-S-l>", "<C-w>L", { desc = "Move window to the right" })
-- vim.keymap.set("n", "<C-S-j>", "<C-w>J", { desc = "Move window to the lower" })
-- vim.keymap.set("n", "<C-S-k>", "<C-w>K", { desc = "Move window to the upper" })

-- [[ Basic Autocommands ]]
--  See `:help lua-guide-autocommands`

-- Highlight when yanking (copying) text
--  Try it with `yap` in normal mode
--  See `:help vim.hl.on_yank()`
vim.api.nvim_create_autocmd("TextYankPost", {
	desc = "Highlight when yanking (copying) text",
	group = vim.api.nvim_create_augroup("kickstart-highlight-yank", { clear = true }),
	callback = function()
		vim.hl.on_yank()
	end,
})

-- [[ Install `lazy.nvim` plugin manager ]]
--    See `:help lazy.nvim.txt` or https://github.com/folke/lazy.nvim for more info
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
	if vim.v.shell_error ~= 0 then
		error("Error cloning lazy.nvim:\n" .. out)
	end
end

---@type vim.Option
local rtp = vim.opt.rtp
rtp:prepend(lazypath)

-- ASCII art definitions
Monster = {
	[[              \                  /               ]],
	[[     _________))                ((__________     ]],
	[[    /.-------./\\    \    /    //\.--------.\\    ]],
	[[   //#######//##\\   ))  ((   //##\\########\\   ]],
	[[  //#######//###((  ((    ))  ))###\\########\\  ]],
	[[ ((#######((#####\\  \\  //  //#####))########)) ]],
	[[  \##' `###\######\\  \)(/  //######/####' `##/  ]],
	[[   )'    ``#)'  `##\`->oo<-'/##'  `(#''     `(   ]],
	[[           (       ``\`..'/''       )            ]],
	[[                      \"\"(                       ]],
	[[                       `- )                      ]],
	[[                       / /                       ]],
	[[                      ( /\                       ]],
	[[                      /\| \                      ]],
	[[                     (  \                        ]],
	[[                         )                       ]],
	[[                        /                        ]],
	[[                       (                         ]],
	[[                       `                         ]],
}

BagEnd = {
	[[
                      . .:.:.:.:. .:\     /:. .:.:.:.:. ,
               .-._  `..:.:. . .:.:`- -':.:. . .:.:.,'  _.-.
              .:.:.`-._`-._..-''_...---..._``-.._.-'_.-'.:.:.
           .:.:. . .:_.`' _..-''._________,``-.._ `.._:. . .:.:.
        .:.:. . . ,-'_.-''      ||_-(O)-_||      ``-._`-. . . .:.:.
       .:. . . .,'_.'           '---------'           `._`.. . . .:.
     :.:. . . ,','               _________               `.`. . . .:.:
    `.:.:. .,','            _.-''_________``-._            `._.     _.'
  -._  `._./ /            ,'_.-'' ,       ``-._`.          ,' '`:..'  _.-
 .:.:`-.._' /           ,','                   `.`.       /'  '  \\.-':.:.
 :.:. . ./ /          ,','               ,       `.`.    / '  '  '\\. .:.: 
:.:. . ./ /          / /    ,                      \ \  :  '  '  ' \\. .:.:
.:. . ./ /          / /            ,          ,     \ \ :  '  '  ' '::. .:.
:. . .: :    o     / /                               \ ;'  '  '  ' ':: . .:
.:. . | |   /_\   : :     ,                      ,    : '  '  '  ' ' :: .:.
:. . .| |  ((<))  | |,          ,       ,             |\'__',-._.' ' ||. .:
.:.:. | |   `-'   | |---....____                      | ,---\/--/  ' ||:.:.
------| |         : :    ,.     ```--..._   ,         |''  '  '  ' ' ||----
_...--. |  ,       \ \             ,.    `-._     ,  /: '  '  '  ' ' ;;..._
:.:. .| | -O-       \ \    ,.                `._    / /:'  '  '  ' ':: .:.:
.:. . | |_(`__       \ \                        `. / / :'  '  '  ' ';;. .:.
:. . .<' (_)  `>      `.`.          ,.    ,.     ,','   \  '  '  ' ;;. . .:
.:. . |):-.--'(         `.`-._  ,.           _,-','      \ '  '  '//| . .:.
:. . .;)()(__)(___________`-._`-.._______..-'_.-'_________\'  '  //_:. . .:
.:.:,' \/\/--\/--------------------------------------------`._',;'`. `.:.:.
:.,' ,' ,'  ,'  /   /   /   ,-------------------.   \   \   \  `. `.`. `..:
,' ,'  '   /   /   /   /   //                   \\   \   \   \   \  ` `.SSt
]],
}


Hydra = {
	[[   ⣴⣶⣤⡤⠦⣤⣀⣤⠆     ⣈⣭⣿⣶⣿⣦⣼⣆          ]],
	[[    ⠉⠻⢿⣿⠿⣿⣿⣶⣦⠤⠄⡠⢾⣿⣿⡿⠋⠉⠉⠻⣿⣿⡛⣦       ]],
	[[          ⠈⢿⣿⣟⠦ ⣾⣿⣿⣷    ⠻⠿⢿⣿⣧⣄     ]],
	[[           ⣸⣿⣿⢧ ⢻⠻⣿⣿⣷⣄⣀⠄⠢⣀⡀⠈⠙⠿⠄    ]],
	[[          ⢠⣿⣿⣿⠈    ⣻⣿⣿⣿⣿⣿⣿⣿⣛⣳⣤⣀⣀   ]],
	[[   ⢠⣧⣶⣥⡤⢄ ⣸⣿⣿⠘  ⢀⣴⣿⣿⡿⠛⣿⣿⣧⠈⢿⠿⠟⠛⠻⠿⠄  ]],
	[[  ⣰⣿⣿⠛⠻⣿⣿⡦⢹⣿⣷   ⢊⣿⣿⡏  ⢸⣿⣿⡇ ⢀⣠⣄⣾⠄   ]],
	[[ ⣠⣿⠿⠛ ⢀⣿⣿⣷⠘⢿⣿⣦⡀ ⢸⢿⣿⣿⣄ ⣸⣿⣿⡇⣪⣿⡿⠿⣿⣷⡄  ]],
	[[ ⠙⠃   ⣼⣿⡟  ⠈⠻⣿⣿⣦⣌⡇⠻⣿⣿⣷⣿⣿⣿ ⣿⣿⡇ ⠛⠻⢷⣄ ]],
	[[      ⢻⣿⣿⣄   ⠈⠻⣿⣿⣿⣷⣿⣿⣿⣿⣿⡟ ⠫⢿⣿⡆     ]],
	[[       ⠻⣿⣿⣿⣿⣶⣶⣾⣿⣿⣿⣿⣿⣿⣿⣿⡟⢀⣀⣤⣾⡿⠃     ]],
}

Bonsai = {
	[[       ,.,                             ]],
	[[      MMMM_    ,..,                    ]],
	[[       "_ "__"MMMMM          ,...,,    ]],
	[[ ,..., __." --"    ,.,     _-"MMMMMMM  ]],
	[[MMMMMM"___ "_._   MMM"_."" _ """"""""    ]],
	[[ """"""    "" , \_.   "_. ."            ]],
	[[        ,., _"__ \__./ ."              ]],
	[[       MMMMM_"  "_    ./               ]],
	[[        ''''      (    )               ]],
	[[ ._______________.-'____"---._.        ]],
	[[  \                          /         ]],
	[[   \________________________/          ]],
	[[   (_)                    (_)          ]],
}

-- [[ Configure and install plugins ]]
--
--  To check the current status of your plugins, run
--    :Lazy
--
--  You can press `?` in this menu for help. Use `:q` to close the window
--
--  To update plugins you can run
--    :Lazy update
--
-- NOTE: Here is where you install your plugins.
require("lazy").setup({
	-- NOTE: Plugins can be added with a link (or for a github repo: 'owner/repo' link).
	"NMAC427/guess-indent.nvim", -- Detect tabstop and shiftwidth automatically

	-- NOTE: Plugins can also be added by using a table,
	-- with the first argument being the link and the following
	-- keys can be used to configure plugin behavior/loading/etc.
	--
	-- Use `opts = {}` to automatically pass options to a plugin's `setup()` function, forcing the plugin to be loaded.
	--

	-- Alternatively, use `config = function() ... end` for full control over the configuration.
	-- If you prefer to call `setup` explicitly, use:
	--    {
	--        'lewis6991/gitsigns.nvim',
	--        config = function()
	--            require('gitsigns').setup({
	--                -- Your gitsigns configuration here
	--            })
	--        end,
	--    }
	--
	-- Here is a more advanced example where we pass configuration
	-- options to `gitsigns.nvim`.
	--
	-- See `:help gitsigns` to understand what the configuration keys do
	{ -- Adds git related signs to the gutter, as well as utilities for managing changes
		"lewis6991/gitsigns.nvim",
		opts = {
			signs = {
				add = { text = "+" },
				change = { text = "~" },
				delete = { text = "-" },
				topdelete = { text = "‾" },
				changedelete = { text = "~" },
			},
		},
	},

	-- NOTE: Plugins can also be configured to run Lua code when they are loaded.
	--
	-- This is often very useful to both group configuration, as well as handle
	-- lazy loading plugins that don't need to be loaded immediately at startup.
	--
	-- For example, in the following configuration, we use:
	--  event = 'VimEnter'
	--
	-- which loads which-key before all the UI elements are loaded. Events can be
	-- normal autocommands events (`:help autocmd-events`).
	--
	-- Then, because we use the `opts` key (recommended), the configuration runs
	-- after the plugin has been loaded as `require(MODULE).setup(opts)`.

	{ -- Useful plugin to show you pending keybinds.
		"folke/which-key.nvim",
		event = "VimEnter", -- Sets the loading event to 'VimEnter'
		opts = {
			-- delay between pressing a key and opening which-key (milliseconds)
			-- this setting is independent of vim.o.timeoutlen
			delay = 0,
			-- Only trigger which-key for leader to avoid extra work on other prefixes.
			triggers = {
				{ "<leader>", mode = "n" },
				{ "<leader>", mode = "x" },
			},
			icons = {
				-- set icon mappings to true if you have a Nerd Font
				mappings = vim.g.have_nerd_font,
				-- If you are using a Nerd Font: set icons.keys to an empty table which will use the
				-- default which-key.nvim defined Nerd Font icons, otherwise define a string table
				keys = vim.g.have_nerd_font and {} or {
					Up = "<Up> ",
					Down = "<Down> ",
					Left = "<Left> ",
					Right = "<Right> ",
					C = "<C-…> ",
					M = "<M-…> ",
					D = "<D-…> ",
					S = "<S-…> ",
					CR = "<CR> ",
					Esc = "<Esc> ",
					ScrollWheelDown = "<ScrollWheelDown> ",
					ScrollWheelUp = "<ScrollWheelUp> ",
					NL = "<NL> ",
					BS = "<BS> ",
					Space = "<Space> ",
					Tab = "<Tab> ",
					F1 = "<F1>",
					F2 = "<F2>",
					F3 = "<F3>",
					F4 = "<F4>",
					F5 = "<F5>",
					F6 = "<F6>",
					F7 = "<F7>",
					F8 = "<F8>",
					F9 = "<F9>",
					F10 = "<F10>",
					F11 = "<F11>",
					F12 = "<F12>",
				},
			},

			-- Document existing key chains
			spec = {
				{ "<leader>s", group = "[S]earch" },
				{ "<leader>t", group = "[T]oggle" },
				{ "<leader>h", group = "Git [H]unk", mode = { "n", "v" } },
				{ "<leader>g", group = "[G]it" },
				{ "<leader>a", desc = "Harpoon: Add file" },
			},
		},
	},

	-- NOTE: Plugins can specify dependencies.
	--
	-- The dependencies are proper plugin specifications as well - anything
	-- you do for a plugin at the top level, you can do for a dependency.
	--
	-- Use the `dependencies` key to specify the dependencies of a particular plugin

	{ -- Fuzzy Finder (files, lsp, etc)
		"nvim-telescope/telescope.nvim",
		event = "VimEnter",
		dependencies = {
			"nvim-lua/plenary.nvim",
			{ -- If encountering errors, see telescope-fzf-native README for installation instructions
				"nvim-telescope/telescope-fzf-native.nvim",

				-- `build` is used to run some command when the plugin is installed/updated.
				-- This is only run then, not every time Neovim starts up.
				build = "make",

				-- `cond` is a condition used to determine whether this plugin should be
				-- installed and loaded.
				cond = function()
					return vim.fn.executable("make") == 1
				end,
			},
			{ "nvim-telescope/telescope-ui-select.nvim" },

			-- Useful for getting pretty icons, but requires a Nerd Font.
			{ "nvim-tree/nvim-web-devicons", enabled = vim.g.have_nerd_font },
		},
		config = function()
			-- Telescope is a fuzzy finder that comes with a lot of different things that
			-- it can fuzzy find! It's more than just a "file finder", it can search
			-- many different aspects of Neovim, your workspace, LSP, and more!
			--
			-- The easiest way to use Telescope, is to start by doing something like:
			--  :Telescope help_tags
			--
			-- After running this command, a window will open up and you're able to
			-- type in the prompt window. You'll see a list of `help_tags` options and
			-- a corresponding preview of the help.
			--
			-- Two important keymaps to use while in Telescope are:
			--  - Insert mode: <c-/>
			--  - Normal mode: ?
			--
			-- This opens a window that shows you all of the keymaps for the current
			-- Telescope picker. This is really useful to discover what Telescope can
			-- do as well as how to actually do it!

			-- [[ Configure Telescope ]]
			-- See `:help telescope` and `:help telescope.setup()`
			require("telescope").setup({
				-- You can put your default mappings / updates / etc. in here
				--  All the info you're looking for is in `:help telescope.setup()`
				--
				-- pickers = {}
				extensions = {
					["ui-select"] = {
						require("telescope.themes").get_dropdown(),
					},
				},
			})

			-- Enable Telescope extensions if they are installed
			pcall(require("telescope").load_extension, "fzf")
			pcall(require("telescope").load_extension, "ui-select")

			-- See `:help telescope.builtin`
			local builtin = require("telescope.builtin")
			vim.keymap.set("n", "<leader>sh", builtin.help_tags, { desc = "[S]earch [H]elp" })
			vim.keymap.set("n", "<leader>sk", builtin.keymaps, { desc = "[S]earch [K]eymaps" })
			vim.keymap.set("n", "<leader>sf", builtin.find_files, { desc = "[S]earch [F]iles" })
			vim.keymap.set("n", "<leader>ss", builtin.builtin, { desc = "[S]earch [S]elect Telescope" })
			vim.keymap.set("n", "<leader>sw", builtin.grep_string, { desc = "[S]earch current [W]ord" })
			vim.keymap.set("n", "<leader>sg", builtin.live_grep, { desc = "[S]earch by [G]rep" })
			vim.keymap.set("n", "<leader>sb", builtin.buffers, { desc = "[S]earch [B]uffers" })
			vim.keymap.set("n", "<leader>sd", builtin.diagnostics, { desc = "[S]earch [D]iagnostics" })
			vim.keymap.set("n", "<leader>sr", builtin.resume, { desc = "[S]earch [R]esume" })
			vim.keymap.set("n", "<leader>s.", builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
			vim.keymap.set("n", "<leader><leader>", function()
				builtin.find_files({
					hidden = true,
					no_ignore = true,
					file_ignore_patterns = {
						"^%.git/",
						"^%.git.*",
						"^node_modules/",
						"^vendor/",
						"^%.bundle/",
						"^%.yardoc/",
					},
				})
			end, { desc = "[S]earch [F]iles" })

			-- Slightly advanced example of overriding default behavior and theme
			vim.keymap.set("n", "<leader>/", function()
				-- You can pass additional configuration to Telescope to change the theme, layout, etc.
				builtin.live_grep(require("telescope.themes").get_dropdown({
					winblend = 10,
					previewer = true,
				}))
			end, { desc = "[/] Fuzzily search for a string" })

			-- It's also possible to pass additional configuration options.
			--  See `:help telescope.builtin.live_grep()` for information about particular keys
			vim.keymap.set("n", "<leader>s/", function()
				builtin.live_grep({
					grep_open_files = true,
					prompt_title = "Live Grep in Open Files",
				})
			end, { desc = "[S]earch [/] in Open Files" })

			-- Shortcut for searching your Neovim configuration files
			vim.keymap.set("n", "<leader>sn", function()
				builtin.find_files({ cwd = vim.fn.stdpath("config") })
			end, { desc = "[S]earch [N]eovim files" })

			-- Session management
			vim.keymap.set("n", "<leader>sp", function()
				local persistence = require("persistence")
				persistence.save()
				persistence.select()
			end, { desc = "[S]earch [P]rojects (sessions)" })
		end,
	},

	-- LSP Plugins
	{
		-- `lazydev` configures Lua LSP for your Neovim config, runtime and plugins
		-- used for completion, annotations and signatures of Neovim apis
		"folke/lazydev.nvim",
		ft = "lua",
		opts = {
			library = {
				-- Load luvit types when the `vim.uv` word is found
				{ path = "${3rd}/luv/library", words = { "vim%.uv" } },
			},
		},
	},
	{
		-- Main LSP Configuration
		"neovim/nvim-lspconfig",
		dependencies = {
			-- Automatically install LSPs and related tools to stdpath for Neovim
			-- Mason must be loaded before its dependents so we need to set it up here.
			-- NOTE: `opts = {}` is the same as calling `require('mason').setup({})`
			{ "mason-org/mason.nvim", opts = {} },
			"mason-org/mason-lspconfig.nvim",
			"WhoIsSethDaniel/mason-tool-installer.nvim",

			-- Useful status updates for LSP.
			{ "j-hui/fidget.nvim", opts = {} },

			-- Allows extra capabilities provided by blink.cmp
			"saghen/blink.cmp",
		},
		config = function()
			-- Brief aside: **What is LSP?**
			--
			-- LSP is an initialism you've probably heard, but might not understand what it is.
			--
			-- LSP stands for Language Server Protocol. It's a protocol that helps editors
			-- and language tooling communicate in a standardized fashion.
			--
			-- In general, you have a "server" which is some tool built to understand a particular
			-- language (such as `gopls`, `lua_ls`, `rust_analyzer`, etc.). These Language Servers
			-- (sometimes called LSP servers, but that's kind of like ATM Machine) are standalone
			-- processes that communicate with some "client" - in this case, Neovim!
			--
			-- LSP provides Neovim with features like:
			--  - Go to definition
			--  - Find references
			--  - Autocompletion
			--  - Symbol Search
			--  - and more!
			--
			-- Thus, Language Servers are external tools that must be installed separately from
			-- Neovim. This is where `mason` and related plugins come into play.
			--
			-- If you're wondering about lsp vs treesitter, you can check out the wonderfully
			-- and elegantly composed help section, `:help lsp-vs-treesitter`

			--  This function gets run when an LSP attaches to a particular buffer.
			--    That is to say, every time a new file is opened that is associated with
			--    an lsp (for example, opening `main.rs` is associated with `rust_analyzer`) this
			--    function will be executed to configure the current buffer
			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("kickstart-lsp-attach", { clear = true }),
				callback = function(event)
					-- NOTE: Remember that Lua is a real programming language, and as such it is possible
					-- to define small helper and utility functions so you don't have to repeat yourself.
					--
					-- In this case, we create a function that lets us more easily define mappings specific
					-- for LSP related items. It sets the mode, buffer and description for us each time.
					local map = function(keys, func, desc, mode)
						mode = mode or "n"
						vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
					end

					-- LSP quit (remove this conflicting mapping)

					-- Rename the variable under your cursor.
					--  Most Language Servers support renaming across files, etc.
					map("grn", vim.lsp.buf.rename, "[R]e[n]ame")

					-- Execute a code action, usually your cursor needs to be on top of an error
					-- or a suggestion from your LSP for this to activate.
					map("gra", vim.lsp.buf.code_action, "[G]oto Code [A]ction", { "n", "x" })

					-- Find references for the word under your cursor.
					map("grr", require("telescope.builtin").lsp_references, "[G]oto [R]eferences")

					-- Jump to the implementation of the word under your cursor.
					--  Useful when your language has ways of declaring types without an actual implementation.
					map("gri", require("telescope.builtin").lsp_implementations, "[G]oto [I]mplementation")

					-- Jump to the definition of the word under your cursor.
					--  This is where a variable was first declared, or where a function is defined, etc.
					--  To jump back, press <C-t>.
					map("grd", require("telescope.builtin").lsp_definitions, "[G]oto [D]efinition")

					-- WARN: This is not Goto Definition, this is Goto Declaration.
					--  For example, in C this would take you to the header.
					map("grD", vim.lsp.buf.declaration, "[G]oto [D]eclaration")

					-- Fuzzy find all the symbols in your current document.
					--  Symbols are things like variables, functions, types, etc.
					map("gO", require("telescope.builtin").lsp_document_symbols, "Open Document Symbols")

					-- Fuzzy find all the symbols in your current workspace.
					--  Similar to document symbols, except searches over your entire project.
					map("gW", require("telescope.builtin").lsp_dynamic_workspace_symbols, "Open Workspace Symbols")

					-- Jump to the type of the word under your cursor.
					--  Useful when you're not sure what type a variable is and you want to see
					--  the definition of its *type*, not where it was *defined*.
					map("grt", require("telescope.builtin").lsp_type_definitions, "[G]oto [T]ype Definition")

					-- This function resolves a difference between neovim nightly (version 0.11) and stable (version 0.10)
					---@param client vim.lsp.Client
					---@param method vim.lsp.protocol.Method
					---@param bufnr? integer some lsp support methods only in specific files
					---@return boolean
					local function client_supports_method(client, method, bufnr)
						if vim.fn.has("nvim-0.11") == 1 then
							return client:supports_method(method, bufnr)
						else
							return client.supports_method(method, { bufnr = bufnr })
						end
					end

					-- The following two autocommands are used to highlight references of the
					-- word under your cursor when your cursor rests there for a little while.
					--    See `:help CursorHold` for information about when this is executed
					--
					-- When you move your cursor, the highlights will be cleared (the second autocommand).
					local client = vim.lsp.get_client_by_id(event.data.client_id)
					if
						client
						and client_supports_method(
							client,
							vim.lsp.protocol.Methods.textDocument_documentHighlight,
							event.buf
						)
					then
						local highlight_augroup =
							vim.api.nvim_create_augroup("kickstart-lsp-highlight", { clear = false })
						vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
							buffer = event.buf,
							group = highlight_augroup,
							callback = vim.lsp.buf.document_highlight,
						})

						vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
							buffer = event.buf,
							group = highlight_augroup,
							callback = vim.lsp.buf.clear_references,
						})

						vim.api.nvim_create_autocmd("LspDetach", {
							group = vim.api.nvim_create_augroup("kickstart-lsp-detach", { clear = true }),
							callback = function(event2)
								vim.lsp.buf.clear_references()
								vim.api.nvim_clear_autocmds({ group = "kickstart-lsp-highlight", buffer = event2.buf })
							end,
						})
					end

					-- The following code creates a keymap to toggle inlay hints in your
					-- code, if the language server you are using supports them
					--
					-- This may be unwanted, since they displace some of your code
					if
						client
						and client_supports_method(client, vim.lsp.protocol.Methods.textDocument_inlayHint, event.buf)
					then
						map("<leader>th", function()
							vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }))
						end, "[T]oggle Inlay [H]ints")
					end

					-- Hover on cursor hold (with proper capability check) - DISABLED for performance
					-- if client and client_supports_method(client, vim.lsp.protocol.Methods.textDocument_hover, event.buf) then
					--   vim.api.nvim_create_autocmd('CursorHold', {
					--     buffer = event.buf,
					--     callback = function()
					--       pcall(vim.lsp.buf.hover)
					--     end,
					--   })
					-- end
				end,
			})

			-- Diagnostic Config
			-- See :help vim.diagnostic.Opts
			vim.diagnostic.config({
				severity_sort = true,
				float = { border = "rounded", source = "if_many" },
				underline = { severity = vim.diagnostic.severity.ERROR },
				signs = vim.g.have_nerd_font and {
					text = {
						[vim.diagnostic.severity.ERROR] = "󰅚 ",
						[vim.diagnostic.severity.WARN] = "󰀪 ",
						[vim.diagnostic.severity.INFO] = "󰋽 ",
						[vim.diagnostic.severity.HINT] = "󰌶 ",
					},
				} or {},
				virtual_text = {
					source = "if_many",
					spacing = 2,
					format = function(diagnostic)
						local diagnostic_message = {
							[vim.diagnostic.severity.ERROR] = diagnostic.message,
							[vim.diagnostic.severity.WARN] = diagnostic.message,
							[vim.diagnostic.severity.INFO] = diagnostic.message,
							[vim.diagnostic.severity.HINT] = diagnostic.message,
						}
						return diagnostic_message[diagnostic.severity]
					end,
				},
			})

			-- LSP servers and clients are able to communicate to each other what features they support.
			--  By default, Neovim doesn't support everything that is in the LSP specification.
			--  When you add blink.cmp, luasnip, etc. Neovim now has *more* capabilities.
			--  So, we create new capabilities with blink.cmp, and then broadcast that to the servers.
			local capabilities = require("blink.cmp").get_lsp_capabilities()

			-- Enable the following language servers
			--  Feel free to add/remove any LSPs that you want here. They will automatically be installed.
			--
			--  Add any additional override configuration in the following tables. Available keys are:
			--  - cmd (table): Override the default command used to start the server
			--  - filetypes (table): Override the default list of associated filetypes for the server
			--  - capabilities (table): Override fields in capabilities. Can be used to disable certain LSP features.
			--  - settings (table): Override the default settings passed when initializing the server.
			--        For example, to see the options for `lua_ls`, you could go to: https://luals.github.io/wiki/settings/
			local servers = {
				-- Remove gopls from here since go.nvim handles it
				-- gopls = {
				--   settings = {
				--     gopls = {
				--       hoverKind = 'FullDocumentation',
				--       completeUnimported = true,
				--       linksInHover = true,
				--
				--       hints = {
				--         assignVariableTypes = true,
				--         compositeLiteralFields = true,
				--         constantValues = true,
				--         functionTypeParameters = true,
				--         parameterNames = true,
				--         rangeVariableTypes = true,
				--       },
				--
				--       analyses = {
				--         unusedparams = true,
				--         unreachable = true,
				--         nilness = true,
				--         shadow = true,
				--       },
				--     },
				--   },
				--   filetypes = { 'go', 'gomod', 'gowork', 'gotmpl' },
				-- },
				-- pyright = {},
				-- rust_analyzer = {},
				-- ... etc. See `:help lspconfig-all` for a list of all the pre-configured LSPs
				--
				-- Some languages (like typescript) have entire language plugins that can be useful:
				--    https://github.com/pmizio/typescript-tools.nvim
				--
				-- But for many setups, the LSP (`ts_ls`) will work just fine
				-- ts_ls = {},
				--

				lua_ls = {
					-- cmd = { ... },
					-- filetypes = { ... },
					-- capabilities = {},
					settings = {
						Lua = {
							completion = {
								callSnippet = "Replace",
							},
							-- You can toggle below to ignore Lua_LS's noisy `missing-fields` warnings
							-- diagnostics = { disable = { 'missing-fields' } },
						},
					},
				},
			}

			-- Ensure the servers and tools above are installed
			--
			-- To check the current status of installed tools and/or manually install
			-- other tools, you can run
			--    :Mason
			--
			-- You can press `g?` for help in this menu.
			--
			-- `mason` had to be setup earlier: to configure its options see the
			-- `dependencies` table for `nvim-lspconfig` above.
			--
			-- You can add other tools here that you want Mason to install
			-- for you, so that they are available from within Neovim.
			local ensure_installed = vim.tbl_keys(servers or {})
			vim.list_extend(ensure_installed, {
				"stylua", -- Used to format Lua code
				{ "gopls", auto_update = true },
			})
			require("mason-tool-installer").setup({ ensure_installed = ensure_installed })

			require("mason-lspconfig").setup({
				ensure_installed = {}, -- explicitly set to an empty table (Kickstart populates installs via mason-tool-installer)
				automatic_enable = false,
				automatic_installation = false,
				handlers = {
					function(server_name)
						local server = servers[server_name] or {}
						-- This handles overriding only values explicitly passed
						-- by the server configuration above. Useful when disabling
						-- certain features of an LSP (for example, turning off formatting for ts_ls)
						server.capabilities = vim.tbl_deep_extend("force", {}, capabilities, server.capabilities or {})
						require("lspconfig")[server_name].setup(server)
					end,
				},
			})

			vim.lsp.enable({ "lua_ls" })
		end,
	},

	{ -- Autoformat
		"stevearc/conform.nvim",
		event = { "BufWritePre" },
		cmd = { "ConformInfo" },
		keys = {
			{
				"<leader>f",
				function()
					require("conform").format({ async = true, lsp_format = "fallback" })
				end,
				mode = "",
				desc = "[F]ormat buffer",
			},
		},
		opts = {
			notify_on_error = false,
			format_on_save = function(bufnr)
				-- Disable "format_on_save lsp_fallback" for languages that don't
				-- have a well standardized coding style. You can add additional
				-- languages here or re-enable it for the disabled ones.
				local disable_filetypes = { c = true, cpp = true, go = true, gomod = true, gowork = true }
				if disable_filetypes[vim.bo[bufnr].filetype] then
					return nil
				else
					return {
						timeout_ms = 500,
						lsp_format = "fallback",
					}
				end
			end,
			formatters_by_ft = {
				lua = { "stylua" },
				-- Conform can also run multiple formatters sequentially
				-- python = { "isort", "black" },
				--
				-- You can use 'stop_after_first' to run the first available formatter from the list
				-- javascript = { "prettierd", "prettier", stop_after_first = true },
			},
		},
	},

	{ -- Autocompletion
		"saghen/blink.cmp",
		event = "VimEnter",
		version = "1.*",
		dependencies = {
			-- Snippet Engine
			{
				"L3MON4D3/LuaSnip",
				version = "2.*",
				build = (function()
					-- Build Step is needed for regex support in snippets.
					-- This step is not supported in many windows environments.
					-- Remove the below condition to re-enable on windows.
					if vim.fn.has("win32") == 1 or vim.fn.executable("make") == 0 then
						return
					end
					return "make install_jsregexp"
				end)(),
				dependencies = {
					-- `friendly-snippets` contains a variety of premade snippets.
					--    See the README about individual language/framework/plugin snippets:
					--    https://github.com/rafamadriz/friendly-snippets
					-- {
					--   'rafamadriz/friendly-snippets',
					--   config = function()
					--     require('luasnip.loaders.from_vscode').lazy_load()
					--   end,
					-- },
				},
				opts = {},
			},
			"folke/lazydev.nvim",
		},
		--- @module 'blink.cmp'
		--- @type blink.cmp.Config
		opts = {
			keymap = {
				-- 'default' (recommended) for mappings similar to built-in completions
				--   <c-y> to accept ([y]es) the completion.
				--    This will auto-import if your LSP supports it.
				--    This will expand snippets if the LSP sent a snippet.
				-- 'super-tab' for tab to accept
				-- 'enter' for enter to accept
				-- 'none' for no mappings
				--
				-- For an understanding of why the 'default' preset is recommended,
				-- you will need to read `:help ins-completion`
				--
				-- No, but seriously. Please read `:help ins-completion`, it is really good!
				--
				-- All presets have the following mappings:
				-- <tab>/<s-tab>: move to right/left of your snippet expansion
				-- <c-space>: Open menu or open docs if already open
				-- <c-n>/<c-p> or <up>/<down>: Select next/previous item
				-- <c-e>: Hide menu
				-- <c-k>: Toggle signature help
				--
				-- See :h blink-cmp-config-keymap for defining your own keymap
				preset = "default",

				-- For more advanced Luasnip keymaps (e.g. selecting choice nodes, expansion) see:
				--    https://github.com/L3MON4D3/LuaSnip?tab=readme-ov-file#keymaps
			},

			appearance = {
				-- 'mono' (default) for 'Nerd Font Mono' or 'normal' for 'Nerd Font'
				-- Adjusts spacing to ensure icons are aligned
				nerd_font_variant = "mono",
			},

			completion = {
				-- By default, you may press `<c-space>` to show the documentation.
				-- Optionally, set `auto_show = true` to show the documentation after a delay.
				documentation = { auto_show = false, auto_show_delay_ms = 500 },
			},

			sources = {
				default = { "lsp", "path", "snippets", "lazydev" },
				providers = {
					lazydev = { module = "lazydev.integrations.blink", score_offset = 100 },
				},
			},

			snippets = { preset = "luasnip" },

			-- Blink.cmp includes an optional, recommended rust fuzzy matcher,
			-- which automatically downloads a prebuilt binary when enabled.
			--
			-- By default, we use the Lua implementation instead, but you may enable
			-- the rust implementation via `'prefer_rust_with_warning'`
			--
			-- See :h blink-cmp-config-fuzzy for more information
			fuzzy = { implementation = "lua" },

			-- Shows a signature help window while you type arguments for a function
			signature = { enabled = true },
		},
	},

	-- Highlight todo, notes, etc in comments
	{
		"folke/todo-comments.nvim",
		event = "VimEnter",
		dependencies = { "nvim-lua/plenary.nvim" },
		opts = { signs = false },
	},

	{ -- Collection of various small independent plugins/modules
		"echasnovski/mini.nvim",
		config = function()
			-- Better Around/Inside textobjects
			--
			-- Examples:
			--  - va)  - [V]isually select [A]round [)]paren
			--  - yinq - [Y]ank [I]nside [N]ext [Q]uote
			--  - ci'  - [C]hange [I]nside [']quote
			require("mini.ai").setup({ n_lines = 500 })

			-- Add/delete/replace surroundings (brackets, quotes, etc.)
			--
			-- - saiw) - [S]urround [A]dd [I]nner [W]ord [)]Paren
			-- - sd'   - [S]urround [D]elete [']quotes
			-- - sr)'  - [S]urround [R]eplace [)] [']
			require("mini.surround").setup()

			-- Simple and easy statusline.
			--  You could remove this setup call if you don't like it,
			--  and try some other statusline plugin
			local statusline = require("mini.statusline")
			-- set use_icons to true if you have a Nerd Font
			statusline.setup({ use_icons = vim.g.have_nerd_font })

			-- You can configure sections in the statusline by overriding their
			-- default behavior. For example, here we set the section for
			-- cursor location to LINE:COLUMN
			---@diagnostic disable-next-line: duplicate-set-field
			statusline.section_location = function()
				return "%2l:%-2v"
			end

			---@diagnostic disable-next-line: duplicate-set-field
			statusline.section_diagnostics = function()
				local diagnostics = vim.diagnostic.get(0)
				local errors = 0
				local warnings = 0
				for _, d in ipairs(diagnostics) do
					if d.severity == vim.diagnostic.severity.ERROR then
						errors = errors + 1
					elseif d.severity == vim.diagnostic.severity.WARN then
						warnings = warnings + 1
					end
				end
				local result = {}
				if errors > 0 then
					table.insert(result, " " .. errors)
				end
				if warnings > 0 then
					table.insert(result, " " .. warnings)
				end
				return table.concat(result, " ")
			end

			-- Hide file format/encoding info (the ++ symbols)
			---@diagnostic disable-next-line: duplicate-set-field
			statusline.section_fileinfo = function()
				return ""
			end

			-- ... and there is more!
			--  Check out: https://github.com/echasnovski/mini.nvim
		end,
	},
	{ -- Highlight, edit, and navigate code
		"nvim-treesitter/nvim-treesitter",
		branch = "main",
		lazy = false,
		build = ":TSUpdate",
		opts = {
			"bash",
			"c",
			"diff",
			"html",
			"lua",
			"luadoc",
			"markdown",
			"markdown_inline",
			"query",
			"regex",
			"toml",
			"vim",
			"vimdoc",
		},
		config = function(_, languages)
			local treesitter = require("nvim-treesitter")
			if not treesitter.get_installed then
				require("nvim-treesitter.configs").setup({
					ensure_installed = languages,
					auto_install = true,
					highlight = {
						enable = true,
						additional_vim_regex_highlighting = { "ruby" },
					},
					indent = { enable = true, disable = { "ruby" } },
				})
				return
			end

			local installed = {}
			local available = {}

			for _, language in ipairs(treesitter.get_installed("parsers")) do
				installed[language] = true
			end
			for tier = 1, 3 do
				for _, language in ipairs(treesitter.get_available(tier)) do
					available[language] = true
				end
			end

			treesitter.install(languages):await(function(err, success)
				if err or not success then
					vim.schedule(function()
						local detail = err and ": " .. tostring(err) or ""
						vim.notify("Failed to install the default Treesitter parsers" .. detail, vim.log.levels.ERROR)
					end)
					return
				end
				for _, language in ipairs(languages) do
					installed[language] = true
				end
			end)

			local function start_treesitter(bufnr, language)
				if not vim.api.nvim_buf_is_valid(bufnr) then
					return
				end
				local ok, err = pcall(vim.treesitter.start, bufnr, language)
				if not ok then
					vim.notify("Failed to start Treesitter for " .. language .. ": " .. err, vim.log.levels.WARN)
					return
				end
				if language ~= "ruby" then
					vim.bo[bufnr].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
				end
			end

			vim.api.nvim_create_autocmd("FileType", {
				group = vim.api.nvim_create_augroup("kickstart-treesitter", { clear = true }),
				callback = function(args)
					local filetype = vim.bo[args.buf].filetype
					local language = vim.treesitter.language.get_lang(filetype) or filetype
					if installed[language] then
						start_treesitter(args.buf, language)
					elseif available[language] then
						treesitter.install({ language }):await(function(err, success)
							vim.schedule(function()
								if err or not success then
									local detail = err and ": " .. tostring(err) or ""
									vim.notify(
										"Failed to install the Treesitter parser for " .. language .. detail,
										vim.log.levels.WARN
									)
									return
								end
								installed[language] = true
								start_treesitter(args.buf, language)
							end)
						end)
					end
				end,
			})
		end,
		-- There are additional nvim-treesitter modules that you can use to interact
		-- with nvim-treesitter. You should go explore a few and see what interests you:
		--
		--    - Incremental selection: Included, see `:help nvim-treesitter-incremental-selection-mod`
		--    - Show your current context: https://github.com/nvim-treesitter/nvim-treesitter-context
		--    - Treesitter + textobjects: https://github.com/nvim-treesitter/nvim-treesitter-textobjects
	},
	-- {
	--   'catppuccin/nvim',
	--   name = 'catppuccin',
	--   priority = 1000,
	--   config = function()
	--     -- Load the Catppuccin colorscheme
	--     -- You can change the flavor to 'mocha', 'frappe', 'macchiato', or 'latte'
	--     require('catppuccin').setup {
	--       float = {
	--         transparent = false,
	--         solid = true,
	--       },
	--       transparent_background = false, -- Set to false if you want a solid background
	--       term_colors = true, -- Set to false if you don't want terminal colors
	--     }
	--     vim.cmd.colorscheme 'catppuccin'
	--   end,
	-- },
	{
		"rose-pine/neovim",
		name = "rose-pine",
		config = function()
			-- Single source of truth for the theme list. This order is also the
			-- order :ThemeToggle cycles through, and it must stay in step with
			-- THEME_CHOICES in dot_zshrc.tmpl and theme_spec in dot_wezterm.lua.
			local theme_order = {
				"nightshade",
				"aurora",
				"abyss",
				"rosepine",
			}
			-- Themes served by an installed plugin rather than a local module.
			local plugin_colorschemes = { rosepine = "rose-pine-moon" }

			local valid_themes = {}
			for _, name in ipairs(theme_order) do
				valid_themes[name] = true
			end

			local theme_state_file = vim.fn.expand("~/.config/theme/current")

			local function save_theme(theme)
				local dir = vim.fn.fnamemodify(theme_state_file, ":h")
				pcall(vim.fn.mkdir, dir, "p")
				pcall(vim.fn.writefile, { theme }, theme_state_file)
			end

			local function apply_theme(theme, persist)
				if not valid_themes[theme] then
					theme = theme_order[1]
				end

				local plugin_scheme = plugin_colorschemes[theme]
				if plugin_scheme then
					vim.cmd("colorscheme " .. plugin_scheme)
				else
					local ok, mod = pcall(require, "custom." .. theme)
					if not (ok and type(mod) == "table" and mod.setup) then
						vim.notify("Could not load theme " .. theme .. ", falling back", vim.log.levels.ERROR)
						vim.cmd("colorscheme rose-pine-moon")
						vim.g.active_theme = "rosepine"
						if persist ~= false then
							save_theme("rosepine")
						end
						return
					end
					mod.setup()
				end

				vim.g.active_theme = theme
				if persist ~= false then
					save_theme(theme)
				end
			end

			-- Startup order: explicit g var -> NVIM_THEME env -> persisted state file -> fallback.
			local startup_theme = vim.g.active_theme
			if not startup_theme then
				local env_theme = vim.env.NVIM_THEME
				if env_theme and valid_themes[env_theme] then
					startup_theme = env_theme
				end
			end
			local persisted
			if vim.fn.filereadable(theme_state_file) == 1 then
				persisted = vim.fn.readfile(theme_state_file)[1]
			end
			if not startup_theme and persisted and valid_themes[persisted] then
				startup_theme = persisted
			end
			vim.g.active_theme = startup_theme or theme_order[1]
			-- Only write the state file when it holds a missing or retired name.
			-- Persisting on every startup lets a long-lived shell carrying a stale
			-- NVIM_THEME overwrite a newer choice made in another window.
			apply_theme(vim.g.active_theme, not (persisted and valid_themes[persisted]))

			vim.api.nvim_create_user_command("ThemeSet", function(opts)
				local theme = opts.args
				if not valid_themes[theme] then
					vim.notify("Theme must be one of: " .. table.concat(theme_order, ", "), vim.log.levels.ERROR)
					return
				end
				apply_theme(theme)
				vim.notify("Theme set to " .. theme, vim.log.levels.INFO)
			end, {
				nargs = 1,
				complete = function()
					return theme_order
				end,
				desc = "Set colorscheme (" .. table.concat(theme_order, "|") .. ")",
			})

			vim.api.nvim_create_user_command("ThemeToggle", function()
				local current = vim.g.active_theme or theme_order[1]
				local next_theme = theme_order[1]

				for i, item in ipairs(theme_order) do
					if item == current then
						next_theme = theme_order[(i % #theme_order) + 1]
						break
					end
				end

				apply_theme(next_theme)
				vim.notify("Theme set to " .. next_theme, vim.log.levels.INFO)
			end, { desc = "Cycle colorscheme (" .. table.concat(theme_order, "|") .. ")" })
		end,
	},
	{
		"ray-x/go.nvim",
		dependencies = { -- optional packages
			"ray-x/guihua.lua",
			"neovim/nvim-lspconfig",
			"nvim-treesitter/nvim-treesitter",
		},
		opts = {
			-- Reduce memory usage
			lsp_document_formatting = true, -- go.nvim handles formatting via goimports
			lsp_inlay_hints = {
				enable = false, -- Disable inlay hints to reduce memory
			},
		},
		config = function(lp, opts)
			-- Configure go.nvim with proper LSP capabilities
			opts.lsp_cfg = {
				capabilities = require("blink.cmp").get_lsp_capabilities(),
				settings = {
					gopls = {
						analyses = {
							unreachable = true,
							nilness = true,
							unusedparams = true,
							useany = true,
						},
						codelenses = {
							gc_details = false,
							generate = false,
							test = false,
							tidy = false,
						},
						experimentalPostfixCompletions = true,
						gofumpt = true,
						staticcheck = false,
						usePlaceholders = true,
					},
				},
			}

			require("go").setup(opts)
			local format_sync_grp = vim.api.nvim_create_augroup("GoFormat", { clear = true })
			vim.api.nvim_create_autocmd("BufWritePre", {
				pattern = "*.go",
				callback = function()
					require("go.format").goimports()
				end,
				group = format_sync_grp,
			})
		end,
		event = { "CmdlineEnter" },
		ft = { "go", "gomod" },
		build = ':lua require("go.install").update_all_sync()', -- if you need to install/update all binaries
	},
	{
		"folke/snacks.nvim",
		priority = 1000,
		lazy = false,
		config = function()
			-- Auto-open dashboard when closing last buffer
			vim.api.nvim_create_autocmd("BufDelete", {
				group = vim.api.nvim_create_augroup("dashboard_on_close", { clear = true }),
				callback = function()
					vim.schedule(function()
						local buffers = vim.fn.getbufinfo({ buflisted = 1 })
						local real_buffers = {}

						-- Filter out special buffers
						for _, buf in ipairs(buffers) do
							if buf.name ~= "" and not vim.startswith(buf.name, "term://") then
								table.insert(real_buffers, buf)
							end
						end
					end)
				end,
			})
			require("snacks").setup({
				explorer = {
					enabled = true,
					replace_netrw = true,
				},
				picker = { enabled = true },
dashboard = {
enabled = true,
sections = {
{
section = "terminal",
cmd = vim.trim([[
  _img=$(cat ~/.cache/nvim/dashboard_image 2>/dev/null | tr -d '\n')
  _img=${_img:-thisisfine.jpg}
  _src=~/.config/nvim/assets/$_img
  [ -f "$_src" ] || { _img=thisisfine.jpg; _src=~/.config/nvim/assets/$_img; }
  _key=$(printf '%s' "$_img" | tr -cs 'a-zA-Z0-9' '_')
  _cache=~/.cache/nvim/dashboard_${_key}.ansi
  mkdir -p ~/.cache/nvim
  [ -f "$_cache" ] && [ ! "$_src" -nt "$_cache" ] || chafa "$_src" --format symbols --symbols vhalf --size 60x17 --stretch > "$_cache"
  cat "$_cache"
]]),
height = 17,
padding = 1,
ttl = 0,
},
{
section = "keys",
padding = 1,
},
{
icon = " ",
title = "Open PRs",
section = "terminal",
enabled = function()
return Snacks.git.get_root() ~= nil
end,
cmd = [[out=$(gh pr list --limit 8 --json number,title,isDraft,reviewDecision,statusCheckRollup --jq '.[] | (.statusCheckRollup // []) as $ci | (if .isDraft then "🚧" elif .reviewDecision == "CHANGES_REQUESTED" then "🔴" elif .reviewDecision == "APPROVED" then "✅" elif ($ci | any(.[]; .conclusion == "FAILURE" or .conclusion == "TIMED_OUT")) then "❌" elif ($ci | any(.[]; .status != "COMPLETED")) then "🟡" elif .reviewDecision == "REVIEW_REQUIRED" then "👀" else "·" end) as $icon | "  \($icon)  #\(.number)  \(.title[:36])"' 2>/dev/null); if [ -z "$out" ]; then printf "\n  ✓ No open pull requests\n"; else printf "\n%s\n" "$out"; fi]],
height = 10,
padding = 1,
indent = 2,
},
{
pane = 2,
{
section = "terminal",
cmd = [[repo=$(gh repo view --json nameWithOwner -q .nameWithOwner 2>/dev/null) || repo=$(basename "$(git rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null); branch=$(git branch --show-current 2>/dev/null); if [ -n "$repo" ] && [ -n "$branch" ]; then printf "\n  %s · %s\n" "$repo" "$branch"; elif [ -n "$repo" ]; then printf "\n  %s\n" "$repo"; else printf "\n  nvim\n"; fi]],
height = 3,
padding = 0,
indent = 0,
},
{
icon = "󰊢 ",
title = "Contributions",
section = "terminal",
cmd = [[GH_PAGER= gh api graphql -f query='{ viewer { contributionsCollection { contributionCalendar { weeks { contributionDays { contributionCount } } } } } }' --jq '.data.viewer.contributionsCollection.contributionCalendar.weeks as $w | ["S","M","T","W","T","F","S"] as $days | [range(7)] | map(. as $d | "  \($days[$d]) " + ($w | map((.contributionDays[$d] // {"contributionCount":0}).contributionCount) | map(if . == 0 then "·" elif . <= 2 then "░" elif . <= 5 then "▒" elif . <= 8 then "▓" else "█" end) | join(""))) | join("\n")' 2>/dev/null || printf "  (contribution data unavailable)"]],
height = 10,
padding = 1,
indent = 0,
},
{
icon = " ",
title = "My Issues",
section = "terminal",
enabled = function()
return Snacks.git.get_root() ~= nil
end,
cmd = [[out=$(gh issue list --assignee @me --limit 8 --json number,title,labels --jq '.[] | "  #\(.number)  \(.title[:45])\(if (.labels | length) > 0 then "  [\([.labels[].name] | join(", "))]" else "" end)"' 2>/dev/null); if [ -z "$out" ]; then printf "\n  ✓ No issues assigned to you\n"; else printf "\n%s\n" "$out"; fi]],
height = 10,
padding = 1,
indent = 2,
},
{
enabled = function()
return Snacks.git.get_root() == nil
end,
section = "terminal",
cmd = [[printf "\n  Open a project to see issues and PRs\n"]],
height = 3,
padding = 1,
indent = 2,
},
},
},
preset = {
keys = {
{
icon = " ",
key = "i",
desc = "Browse Issues",
action = function()
vim.system(
{ "gh", "issue", "list", "--assignee", "@me", "--limit", "20", "--json", "number,title,url" },
{ text = true },
vim.schedule_wrap(function(out)
if out.code ~= 0 then
vim.notify("gh: " .. (out.stderr or "error"), vim.log.levels.ERROR)
return
end
local issues = vim.json.decode(out.stdout) or {}
if #issues == 0 then
vim.notify("No issues assigned to you", vim.log.levels.INFO)
return
end
local items = vim.tbl_map(function(issue)
return { text = string.format("#%-4d  %s", issue.number, issue.title), url = issue.url }
end, issues)
Snacks.picker.pick({ title = " My Issues", items = items, format = "text", layout = { hidden = { "preview" } }, actions = { confirm = function(picker, item)
picker:close()
vim.ui.open(item.url)
end } })
end)
)
end,
},
{
icon = " ",
key = "p",
desc = "Browse PRs",
action = function()
vim.system(
{ "gh", "pr", "list", "--limit", "20", "--json", "number,title,url,isDraft,reviewDecision,statusCheckRollup" },
{ text = true },
vim.schedule_wrap(function(out)
if out.code ~= 0 then
vim.notify("gh: " .. (out.stderr or "error"), vim.log.levels.ERROR)
return
end
local prs = vim.json.decode(out.stdout) or {}
if #prs == 0 then
vim.notify("No open pull requests", vim.log.levels.INFO)
return
end
local items = vim.tbl_map(function(pr)
local ci = pr.statusCheckRollup or {}
local ci_fail = vim.iter(ci):any(function(c) return c.conclusion == "FAILURE" or c.conclusion == "TIMED_OUT" end)
local ci_pending = not ci_fail and vim.iter(ci):any(function(c) return c.status ~= "COMPLETED" end)
local icon = pr.isDraft and "🚧"
  or pr.reviewDecision == "CHANGES_REQUESTED" and "🔴"
  or pr.reviewDecision == "APPROVED" and "✅"
  or ci_fail and "❌"
  or ci_pending and "🟡"
  or pr.reviewDecision == "REVIEW_REQUIRED" and "👀"
  or "·"
return { text = string.format("%s  #%-4d  %s", icon, pr.number, pr.title), url = pr.url }
end, prs)
Snacks.picker.pick({ title = " Open PRs", items = items, format = "text", layout = { hidden = { "preview" } }, actions = { confirm = function(picker, item)
picker:close()
vim.ui.open(item.url)
end } })
end)
)
end,
},
{
icon = " ",
key = "s",
desc = "Swap Image",
action = function()
local assets = vim.fn.expand("~/.config/nvim/assets")
local paths = vim.fn.glob(assets .. "/*", false, true)
local names = vim.tbl_filter(function(name)
return name:match("%.[jJpPgGwW][pPnNeE][gGeEfF]?[pP]?$")
end, vim.tbl_map(function(p)
return vim.fn.fnamemodify(p, ":t")
end, paths))
if #names == 0 then
vim.notify("No images found in " .. assets, vim.log.levels.WARN)
return
end
vim.ui.select(names, { prompt = "Swap Dashboard Image" }, function(choice)
if not choice then return end
local f = io.open(vim.fn.expand("~/.cache/nvim/dashboard_image"), "w")
if f then f:write(choice); f:close() end
vim.schedule(function() Snacks.dashboard.open() end)
end)
end,
},
},
},
},
zen = { enabled = true },
})
		end,
		keys = {
			{
				"<leader>z",
				function()
					Snacks.zen()
				end,
				desc = "Toggle Zen Mode",
			},
		},
	},
	{ "tpope/vim-fugitive" },
	-- { 'tpope/vim-rails' },
	{ "tpope/vim-rhubarb" },
	{
		"akinsho/toggleterm.nvim",
		version = "*",
		opts = {
			direction = "float",
			auto_scroll = true,
			float_opts = {
				border = "curved",
				winblend = 0,
			},
		},
	},
	{
		"akinsho/bufferline.nvim",
		version = "*",
		dependencies = "nvim-tree/nvim-web-devicons",
		opts = {
			options = {
				diagnostics = "nvim_lsp",
				separator_style = "slant",
				numbers = "ordinal",
			},
		},
	},
	{
		"folke/noice.nvim",
		event = "VeryLazy",
		opts = {
			-- add any options here
		},
		dependencies = {
			-- if you lazy-load any plugin below, make sure to add proper `module="..."` entries
			"MunifTanjim/nui.nvim",
			-- OPTIONAL:
			--   `nvim-notify` is only needed, if you want to use the notification view.
			--   If not available, we use `mini` as the fallback
			"rcarriga/nvim-notify",
		},
		config = function()
			require("noice").setup({
				messages = {
					enabled = true,
					view = "notify",
				},
				routes = {
					{
						filter = {
							event = "notify",
							find = "No information available",
						},
						opts = { skip = true },
					},
				},
				lsp = {
					-- override markdown rendering so that **cmp** and other plugins use **Treesitter**
					override = {
						["vim.lsp.util.convert_input_to_markdown_lines"] = true,
						["vim.lsp.util.stylize_markdown"] = true,
						["cmp.entry.get_documentation"] = true,
					},
				},
				presets = {
					-- you can enable a preset by setting it to true, or a table that will override the preset config
					-- you can also add custom presets that you can enable/disable with enabled=true
					bottom_search = false, -- use a classic bottom cmdline for search
					command_palette = true, -- position the cmdline and popupmenu together
					long_message_to_split = false, -- long messages will be sent to a split
					inc_rename = false, -- enables an input dialog for inc-rename.nvim
				},
			})

			vim.keymap.set("n", "<leader>sm", "<cmd>Noice history<cr>", { desc = "[S]earch [M]essages" })
		end,
	},
	{
		"folke/trouble.nvim",
		opts = {
			auto_jump = true,
			focus = true,
			pinned = true,
		}, -- for default options, refer to the configuration section for custom setup.
		cmd = "Trouble",
		keys = {},
	},
	{
		"folke/persistence.nvim",
		event = "BufReadPre",
		opts = {},
		config = function(_, opts)
			-- Configure sessionoptions to exclude problematic buffers
			vim.opt.sessionoptions = {
				"blank",
				"buffers",
				"curdir",
				"folds",
				"help",
				"tabpages",
				"winsize",
				"winpos",
				"terminal",
			}

			opts.options = vim.opt.sessionoptions:get() -- use current sessionoptions
			require("persistence").setup(opts)
		end,
	},
	{
		"ThePrimeagen/harpoon",
		branch = "harpoon2",
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			local harpoon = require("harpoon")

			-- REQUIRED - Setup harpoon with shared state across worktrees
			harpoon:setup({
				settings = {
					save_on_toggle = true,
					sync_on_ui_close = true,
					key = function()
						-- Use git repository root as the key so all worktrees share the same marks
						local handle = io.popen("git rev-parse --show-toplevel 2>/dev/null")
						if handle then
							local result = handle:read("*a")
							handle:close()
							if result and result ~= "" then
								return vim.trim(result)
							end
						end
						-- Fallback to current working directory if not in a git repo
						return vim.uv.cwd()
					end,
				},
			})

			-- Basic harpoon keymaps
			vim.keymap.set("n", "<leader>a", function()
				harpoon:list():add()
			end, { desc = "Harpoon: Add file" })
			vim.keymap.set("n", "<C-e>", function()
				harpoon.ui:toggle_quick_menu(harpoon:list())
			end, { desc = "Harpoon: Toggle quick menu" })

			-- Navigate to specific harpoon entries
			-- Telescope integration for harpoon
			local function toggle_telescope_harpoon()
				local harpoon_files = harpoon:list()
				local file_paths = {}
				for _, item in ipairs(harpoon_files.items) do
					table.insert(file_paths, item.value)
				end

				require("telescope.pickers")
					.new({}, {
						prompt_title = "Harpoon",
						finder = require("telescope.finders").new_table({
							results = file_paths,
						}),
						previewer = require("telescope.config").values.file_previewer({}),
						sorter = require("telescope.config").values.generic_sorter({}),
					})
					:find()
			end

			-- Alternative keymap for telescope harpoon view
			vim.keymap.set("n", "<leader>sh", toggle_telescope_harpoon, { desc = "[S]earch [H]arpoon files" })
		end,
	},

	-- The following comments only work if you have downloaded the kickstart repo, not just copy pasted the
	-- init.lua. If you want these files, they are in the repository, so you can just download them and
	-- place them in the correct locations.

	-- NOTE: Next step on your Neovim journey: Add/Configure additional plugins for Kickstart
	--
	--  Here are some example plugins that I've included in the Kickstart repository.
	--  Uncomment any of the lines below to enable them (you will need to restart nvim).
	--
	require("kickstart.plugins.debug"),
	require("kickstart.plugins.indent_line"),
	-- require 'kickstart.plugins.lint',
	require("kickstart.plugins.autopairs"),
	require("kickstart.plugins.gitsigns"), -- adds gitsigns recommend keymaps

	-- NOTE: The import below can automatically add your own plugins, configuration, etc from `lua/custom/plugins/*.lua`
	--    This is the easiest way to modularize your config.
	--
	--  Uncomment the following line and add your plugins to `lua/custom/plugins/*.lua` to get going.
	{ import = "custom.plugins" },
	--
	-- For additional information with loading, sourcing and examples see `:help lazy.nvim-🔌-plugin-spec`
	-- Or use telescope!
	-- In normal mode type `<space>sh` then write `lazy.nvim-plugin`
	-- you can continue same window with `<space>sr` which resumes last telescope search
}, {
	ui = {
		-- If you are using a Nerd Font: set icons to an empty table which will use the
		-- default lazy.nvim defined Nerd Font icons, otherwise define a unicode icons table
		icons = vim.g.have_nerd_font and {} or {
			cmd = "⌘",
			config = "🛠",
			event = "📅",
			ft = "📂",
			init = "⚙",
			keys = "🗝",
			plugin = "🔌",
			runtime = "💻",
			require = "🌙",
			source = "📄",
			start = "🚀",
			task = "📌",
			lazy = "💤 ",
		},
	},
})

-- The line beneath this is called `modeline`. See `:help modeline`
-- vim: ts=2 sts=2 sw=2 et
