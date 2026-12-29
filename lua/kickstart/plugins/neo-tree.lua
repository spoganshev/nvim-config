-- Neo-tree is a Neovim plugin to browse the file system
-- https://github.com/nvim-neo-tree/neo-tree.nvim

return {
  'nvim-neo-tree/neo-tree.nvim',
  version = '*',
  dependencies = {
    'nvim-lua/plenary.nvim',
    'nvim-tree/nvim-web-devicons', -- not strictly required, but recommended
    'MunifTanjim/nui.nvim',
  },
  lazy = false,
  init = function()
    -- neo-tree's git.status returns early (without the diff against git_base) when
    -- `git status` output is unchanged, so a new git_base shows a stale list. Fill it in.
    local git = require 'neo-tree.git'
    local orig_status = git.status
    git.status = function(path, base_lookup, skip_bubbling, status_opts)
      local status, root, over_base = orig_status(path, base_lookup, skip_bubbling, status_opts)
      local base = root and base_lookup and base_lookup[root]
      if base and not over_base then
        over_base = require('neo-tree.git.diff').diff_name_status(root, base, skip_bubbling)
        git.worktrees[root].status_diff[base] = over_base
      end
      return status, root, over_base
    end

    _G.neotree_git_base = function(ref)
      vim.cmd('Neotree git_status git_base=' .. vim.fn.fnameescape(ref))

      local gs = require 'gitsigns'
      local is_reset = ref == 'HEAD'
      if is_reset then
        gs.change_base(nil, true)
      else
        gs.change_base(ref, true)
      end
      gs.toggle_word_diff(not is_reset)
    end
  end,
  keys = {
    { '\\', ':Neotree toggle last<CR>', desc = 'NeoTree toggle last source', silent = true },
    {
      '<leader>hn',
      function()
        vim.ui.input({ prompt = 'Git base ref: ' }, function(ref)
          if ref and ref ~= '' then
            _G.neotree_git_base(ref)
          end
        end)
      end,
      desc = 'NeoTree git status against base ref',
    },
    { '<leader>hN', function() _G.neotree_git_base 'HEAD' end, desc = 'NeoTree git status reset base', silent = true },
  },
  opts = function()
    -- Grep inside the node under cursor (directory itself, or a file's parent dir)
    local function node_dir(state)
      local node = state.tree:get_node()
      local path = node:get_id()
      if node.type ~= 'directory' then
        path = vim.fn.fnamemodify(path, ':h')
      end
      return path
    end

    return {
      window = {
        mappings = {
          ['\\'] = 'close_window',
          ['<leader>sg'] = 'grep_in_dir',
          ['<leader>sG'] = 'grep_hidden_in_dir',
        },
      },
      commands = {
        grep_in_dir = function(state)
          local dir = node_dir(state)
          _G.telescope_live_grep { search_dirs = { dir }, prompt_title = 'Live Grep: ' .. vim.fn.fnamemodify(dir, ':~') .. '  "pat" -g glob' }
        end,
        grep_hidden_in_dir = function(state)
          local dir = node_dir(state)
          _G.telescope_grep_hidden { search_dirs = { dir }, prompt_title = 'Live Grep (hidden): ' .. vim.fn.fnamemodify(dir, ':~') .. '  "pat" -g glob' }
        end,
      },
    }
  end,
}
