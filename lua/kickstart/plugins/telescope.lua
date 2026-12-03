-- NOTE: Plugins can specify dependencies.
--
-- The dependencies are proper plugin specifications as well - anything
-- you do for a plugin at the top level, you can do for a dependency.
--
-- Use the `dependencies` key to specify the dependencies of a particular plugin

return {
  { -- Fuzzy Finder (files, lsp, etc)
    'nvim-telescope/telescope.nvim',
    event = 'VimEnter',
    dependencies = {
      'nvim-lua/plenary.nvim',
      { -- If encountering errors, see telescope-fzf-native README for installation instructions
        'nvim-telescope/telescope-fzf-native.nvim',

        -- `build` is used to run some command when the plugin is installed/updated.
        -- This is only run then, not every time Neovim starts up.
        build = 'make',

        -- `cond` is a condition used to determine whether this plugin should be
        -- installed and loaded.
        cond = function()
          return vim.fn.executable 'make' == 1
        end,
      },
      { 'nvim-telescope/telescope-ui-select.nvim' },

      -- Useful for getting pretty icons, but requires a Nerd Font.
      { 'nvim-tree/nvim-web-devicons', enabled = vim.g.have_nerd_font },
      { 'nvim-telescope/telescope-file-browser.nvim' },
      { 'nvim-telescope/telescope-live-grep-args.nvim' },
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
      require('telescope').setup {
        -- You can put your default mappings / updates / etc. in here
        --  All the info you're looking for is in `:help telescope.setup()`
        --
        defaults = {
          path_display = { 'filename_first' },
          layout_config = {
            vertical = { width = 0.95, height = 0.95, preview_height = 0.4, mirror = true },
          },
          -- mappings = {
          --   i = { ['<c-enter>'] = 'to_fuzzy_refine' },
          -- },
        },
        pickers = {
          find_files = { layout_strategy = 'vertical', prompt_title = "Find Files: ^start end$ 'exact !not" },
          live_grep = { layout_strategy = 'vertical', prompt_prefix = 'rg> ' },
          grep_string = { layout_strategy = 'vertical', prompt_prefix = 'rg> ' },
        },
        extensions = {
          ['ui-select'] = {
            require('telescope.themes').get_dropdown(),
          },
        },
      }

      vim.api.nvim_create_autocmd('User', {
        pattern = 'TelescopePreviewerLoaded',
        callback = function()
          vim.wo.wrap = true
        end,
      })

      -- Enable Telescope extensions if they are installed
      pcall(require('telescope').load_extension, 'fzf')
      pcall(require('telescope').load_extension, 'ui-select')
      pcall(require('telescope').load_extension, 'live_grep_args')

      local live_grep = function(opts)
        require('telescope').extensions.live_grep_args.live_grep_args(vim.tbl_extend('force', { layout_strategy = 'vertical', prompt_prefix = 'rg> ', prompt_title = 'Live Grep: "pat" -g "*.py" -t py -F' }, opts or {}))
      end
      _G.telescope_live_grep = live_grep

      -- See `:help telescope.builtin`
      local builtin = require 'telescope.builtin'
      local find_files_hidden = function()
        builtin.find_files { hidden = true }
      end
      vim.keymap.set('n', '<leader>sh', builtin.help_tags, { desc = '[S]earch [H]elp' })
      vim.keymap.set('n', '<leader>sk', builtin.keymaps, { desc = '[S]earch [K]eymaps' })
      vim.keymap.set('n', '<leader>sf', builtin.find_files, { desc = '[S]earch [F]iles' })
      vim.keymap.set('n', '<leader>sH', find_files_hidden, { desc = '[S]earch Files [H]idden' })
      vim.keymap.set('n', '<leader>ss', builtin.builtin, { desc = '[S]earch [S]elect Telescope' })
      vim.keymap.set('n', '<leader>sw', builtin.lsp_dynamic_workspace_symbols, { desc = '[S]earch [W]orkspace symbols' })
      vim.keymap.set('n', '<leader>so', builtin.lsp_document_symbols, { desc = '[S]earch document symbols ([O]utline)' })

      local pick_symbol_kinds = function(on_done)
        local pickers = require 'telescope.pickers'
        local finders = require 'telescope.finders'
        local conf = require('telescope.config').values
        local actions = require 'telescope.actions'
        local action_state = require 'telescope.actions.state'

        local kinds = {}
        for _, name in ipairs(vim.lsp.protocol.SymbolKind) do
          if type(name) == 'string' then
            table.insert(kinds, name)
          end
        end
        table.sort(kinds)

        pickers
          .new(require('telescope.themes').get_dropdown { previewer = false }, {
            prompt_title = 'Symbol kinds (<Tab> to multi-select, <CR> to confirm)',
            finder = finders.new_table { results = kinds },
            sorter = conf.generic_sorter {},
            attach_mappings = function(prompt_bufnr)
              actions.select_default:replace(function()
                local picker = action_state.get_current_picker(prompt_bufnr)
                local selected = {}
                for _, entry in ipairs(picker:get_multi_selection()) do
                  table.insert(selected, entry[1]:lower())
                end
                if #selected == 0 then
                  local entry = action_state.get_selected_entry()
                  if entry then
                    table.insert(selected, entry[1]:lower())
                  end
                end
                actions.close(prompt_bufnr)
                if #selected > 0 then
                  vim.schedule(function()
                    on_done(selected)
                  end)
                end
              end)
              return true
            end,
          })
          :find()
      end

      vim.keymap.set('n', '<leader>sW', function()
        pick_symbol_kinds(function(symbols)
          builtin.lsp_dynamic_workspace_symbols { symbols = symbols }
        end)
      end, { desc = '[S]earch [W]orkspace symbols by kind' })
      vim.keymap.set('n', '<leader>sO', function()
        pick_symbol_kinds(function(symbols)
          builtin.lsp_document_symbols { symbols = symbols }
        end)
      end, { desc = '[S]earch document symbols by kind ([O]utline)' })
      vim.keymap.set('n', '<leader>sg', function()
        live_grep()
      end, { desc = '[S]earch by [G]rep' })
      local grep_hidden = function(opts)
        opts = opts or {}
        local excluded = {
          '.git',
          '.venv',
          'venv',
          '__pycache__',
          '.mypy_cache',
          '.ruff_cache',
          '.pytest_cache',
          '.tox',
          'node_modules',
          '.next',
          '.nuxt',
          'vendor',
          '.terraform',
          '.terragrunt-cache',
        }
        local args = { '--hidden' }
        for _, dir in ipairs(excluded) do
          table.insert(args, '--glob')
          table.insert(args, '!**/' .. dir .. '/**')
        end
        live_grep(vim.tbl_extend('force', { additional_args = args, prompt_title = 'Live Grep (hidden): "pat" -g "!dir/**"' }, opts))
      end
      _G.telescope_grep_hidden = grep_hidden
      vim.keymap.set('n', '<leader>sG', function()
        grep_hidden()
      end, { desc = '[S]earch by [G]rep incl. hidden' })
      vim.keymap.set('n', '<leader>sd', builtin.diagnostics, { desc = '[S]earch [D]iagnostics' })
      vim.keymap.set('n', '<leader>sr', builtin.resume, { desc = '[S]earch [R]esume' })
      vim.keymap.set('n', '<leader>s.', builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
      vim.keymap.set('n', '<leader><leader>', builtin.buffers, { desc = '[ ] Find existing buffers' })
      vim.keymap.set('n', '<space>fb', ':Telescope file_browser path=%:p:h select_buffer=true<CR>')

      -- Slightly advanced example of overriding default behavior and theme
      vim.keymap.set('n', '<leader>/', function()
        -- You can pass additional configuration to Telescope to change the theme, layout, etc.
        builtin.current_buffer_fuzzy_find(require('telescope.themes').get_dropdown {
          winblend = 10,
          previewer = false,
        })
      end, { desc = '[/] Fuzzily search in current buffer' })

      -- It's also possible to pass additional configuration options.
      --  See `:help telescope.builtin.live_grep()` for information about particular keys
      vim.keymap.set('n', '<leader>s/', function()
        live_grep {
          grep_open_files = true,
          prompt_title = 'Live Grep in Open Files: "pat" -g glob',
        }
      end, { desc = '[S]earch [/] in Open Files' })

      -- Shortcut for searching your Neovim configuration files
      vim.keymap.set('n', '<leader>sn', function()
        builtin.find_files { cwd = vim.fn.stdpath 'config' }
      end, { desc = '[S]earch [N]eovim files' })
    end,
  },
}
-- vim: ts=2 sts=2 sw=2 et
