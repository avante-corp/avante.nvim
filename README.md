<div align="center">
  <img alt="logo" width="120" src="https://github.com/user-attachments/assets/2e2f2a58-2b28-4d11-afd1-87b65612b2de" />
  <h1>avante.nvim</h1>
</div>

<p align="center">
  <a href="https://neovim.io/" target="_blank"><img src="https://img.shields.io/static/v1?style=flat-square&label=Neovim&message=v0.12%2b&logo=neovim&labelColor=282828&logoColor=8faa80&color=414b32" alt="Neovim: v0.12+" /></a>
  <a href="https://github.com/yetone/avante.nvim/actions/workflows/tests.yaml" target="_blank"><img src="https://img.shields.io/github/actions/workflow/status/yetone/avante.nvim/tests.yaml?style=flat-square&logo=lua&logoColor=c7c7c7&label=CI&labelColor=1E40AF&color=347D39&event=push" alt="CI status" /></a>
  <a href="https://github.com/yetone/avante.nvim/actions/workflows/pre-commit.yaml" target="_blank"><img src="https://img.shields.io/github/actions/workflow/status/yetone/avante.nvim/pre-commit.yaml?style=flat-square&logo=pre-commit&logoColor=ffffff&label=pre-commit&labelColor=FAAF3F&color=347D39&event=push" alt="pre-commit status" /></a>
  <a href="https://discord.gg/QfnEFEdSjz" target="_blank"><img src="https://img.shields.io/discord/1302530866362323016?style=flat-square&logo=discord&label=Discord&logoColor=ffffff&labelColor=7376CF&color=268165" alt="Discord" /></a>
  <a href="https://dotfyle.com/plugins/yetone/avante.nvim"><img src="https://dotfyle.com/plugins/yetone/avante.nvim/shield?style=flat-square" /></a>
</p>

**avante.nvim** is a Neovim plugin designed to emulate the behaviour of the [Cursor](https://www.cursor.com) AI IDE. It provides users with AI-driven code suggestions and the ability to apply these recommendations directly to their source files with minimal effort.

[查看中文版](README_zh.md)

> [!NOTE]
>
> 🥰 This project is undergoing rapid iterations, and many exciting features will be added successively. Stay tuned!

<https://github.com/user-attachments/assets/510e6270-b6cf-459d-9a2f-15b397d1fe53>

<https://github.com/user-attachments/assets/86140bfd-08b4-483d-a887-1b701d9e37dd>

<!-- START doctoc generated TOC please keep comment here to allow auto update -->
<!-- DON'T EDIT THIS SECTION, INSTEAD RE-RUN doctoc TO UPDATE -->
**Table of Contents**

- [Sponsorship ❤️](#sponsorship-)
- [Features preview](#features-preview)
  - [Avante Zen Mode](#avante-zen-mode)
  - [Project instructions with avante.md](#project-instructions-with-avantemd)
- [Installation](#installation)
- [Configuration](#configuration)
  - [Input Provider Configuration](#input-provider-configuration)
  - [Available Completion Sources](#available-completion-sources)
    - [Mentions (`@` trigger)](#mentions--trigger)
    - [Slash Commands (`/` trigger)](#slash-commands--trigger)
    - [Shortcuts (`#` trigger)](#shortcuts--trigger)
  - [Configuration Example](#configuration-example)
  - [MCP integration](#mcp-integration)
  - [3rd party plugins](#3rd-party-plugins)
  - [Highlight Groups](#highlight-groups)
- [Usage](#usage)
  - [Basic Functionality](#basic-functionality)
  - [Key Bindings](#key-bindings)
  - [Commands](#commands)
- [Fast Apply](#fast-apply)
  - [Purpose and Benefits](#purpose-and-benefits)
  - [Configuration](#configuration-1)
  - [Model Options](#model-options)
  - [How It Works](#how-it-works)
- [Provider Authentication](#provider-authentication)
- [ACP Support](#acp-support)
- [RAG Service](#rag-service)
  - [Rag installation](#rag-installation)
  - [Nix Docker image](#nix-docker-image)
  - [RAG configuration](#rag-configuration)
  - [RAG usage](#rag-usage)
- [Tools](#tools)
  - [Add your own tools](#add-your-own-tools)
  - [Disable Tools](#disable-tools)
  - [Web Search Engines](#web-search-engines)
- [Custom prompts](#custom-prompts)
- [TODOs](#todos)
- [Roadmap](#roadmap)
- [FAQ](#faq)
  - [Get notified when LLM answers](#get-notified-when-llm-answers)
  - [How to disable agentic mode?](#how-to-disable-agentic-mode)
- [Contributing](#contributing)
- [Acknowledgments](#acknowledgments)
- [Business Sponsors](#business-sponsors)
- [License](#license)
- [Star History](#star-history)

<!-- END doctoc generated TOC please keep comment here to allow auto update -->


## Sponsorship ❤️

If you like this project, please consider supporting me on Patreon, as it helps me to continue maintaining and improving it:

[Sponsor me](https://patreon.com/yetone)

## Features preview

- **AI-Powered Code Assistance**: Interact with AI to ask questions about your current code file and receive intelligent suggestions for improvement or modification.
- **One-Click Application**: Quickly apply the AI's suggested changes to your source code with a single command, streamlining the editing process and saving time.
- **Project-Specific Instruction Files**: Customize AI behavior by adding a markdown file (`avante.md` by default) in the project root. This file is automatically referenced during workspace changes. You can also configure a custom file name for tailored project instructions.
- **ACP support**: Agent Client Protocol support (codex, gemini, ...)
- **Many providers supported**: openai, anthropic, mistral, deepseek, ollama,
  llama-cpp, ...
- **RAG (optional)**: you can with some extra configuration run a local RAG

### Avante Zen Mode

It is possible to launch avante such that it looks like a typical Vibe Coding Agent CLI using Neovim as frontend. All you need to do is install [./contrib/avante](./contrib/avante) in your PATH (or create the equivalent alias); simply type `avante` in a terminal to enter Avante’s Zen ("standalone") Mode!

The effect is as follows:

<img alt="Avante Zen Mode" src="https://github.com/user-attachments/assets/60880f65-af55-4e4c-a565-23bb63e19251" />

### Project instructions with avante.md


The `avante.md` file allows you to provide project-specific context and instructions to the ai. This file should be placed in your project root and will be automatically referenced during all interactions with avante. Avante is also capable of reading AGENTS.md, CLAUDE.md etc (see `:h avante-prompts.get_agents_rules_prompt`).


## Installation

Avante.nvim consists of lua code + rust libraries for the backend.
`cargo` can be used to build the binaries but you can also fetch prebuilt libraries via `:AvanteBuild` from GitHub.

<details open>

  <summary><a href="https://github.com/folke/lazy.nvim">lazy.nvim</a></summary>

```lua
{
  "yetone/avante.nvim",
  -- if you want to build from source then do `make BUILD_FROM_SOURCE=true`
  -- ⚠️ must add this setting! ! !
  build = vim.fn.has("win32") ~= 0
      and "powershell -ExecutionPolicy Bypass -File Build.ps1 -BuildFromSource false"
      or "make",
  event = "VeryLazy",
  version = false, -- Never set this value to "*"! Never!
  ---@module 'avante'
  ---@type avante.Config
  opts = {
    -- add any opts here
    -- this file can contain specific instructions for your project
    instructions_file = "avante.md",
    -- for example
    provider = "claude",
    providers = {
      claude = {
        endpoint = "https://api.anthropic.com",
        model = "claude-sonnet-5-5",
        extra_request_body = {
          max_tokens = 20480,
        },
      },
      moonshot = {
        endpoint = "https://api.moonshot.ai/v1",
        model = "kimi-k3",
        extra_request_body = {
          max_tokens = 32768,
        },
      },
    },
  },
  dependencies = {
    "MunifTanjim/nui.nvim",
    { "ColinKennedy/mega.cmdparse", dependencies = { "ColinKennedy/mega.logging" } },
    --- The below dependencies are optional,
    "nvim-mini/mini.pick", -- for file_selector provider mini.pick
    "nvim-telescope/telescope.nvim", -- for file_selector provider telescope
    "hrsh7th/nvim-cmp", -- autocompletion for avante commands and mentions
    "Kaiser-Yang/blink-cmp-avante", -- autocompletion for blink.cmp
    "ibhagwan/fzf-lua", -- for file_selector provider fzf
    "folke/snacks.nvim", -- for input provider snacks
    "nvim-tree/nvim-web-devicons", -- or echasnovski/mini.icons
    {
      -- support for image pasting
      "HakonHarnes/img-clip.nvim",
      event = "VeryLazy",
      opts = {
        -- recommended settings
        default = {
          embed_image_as_base64 = false,
          prompt_for_file_name = false,
          drag_and_drop = {
            insert_mode = true,
          },
          -- required for Windows users
          use_absolute_path = true,
        },
      },
    },
    {
      -- Make sure to set this up properly if you have lazy=true
      'MeanderingProgrammer/render-markdown.nvim',
      opts = {
        file_types = {
          "markdown",
          "markdown.Avante" -- until a fix for https://github.com/MeanderingProgrammer/render-markdown.nvim/issues/715 is found
        },
      },
      ft = { "markdown", "Avante" },
    },
  },
}
```

</details>

<details>

  <summary><a href="https://neovim.io/doc/user/pack/">Pack</a></summary>

Pack is an out-of-the-box plugin manager since Neovim v0.12.

```lua
vim.api.nvim_create_autocmd(
  'PackChanged',
  {
    callback = function(ev)
      local name, kind = ev.data.spec.name, ev.data.kind
      if name == 'avante.nvim' and (kind == 'install' or kind == 'update') then
        -- compile avante rust libraries yourself
        vim.system({ 'make' }, { cwd = ev.data.path }):wait()
        -- or restart neovim and call `:AvanteBuild` to download prebuilt libraries
      end
    end
  }
)

vim.pack.add({
  {
    src='https://github.com/avante-corp/avante.nvim',
    version='v0.5.0'  -- use the latest tagged releases x-release-please-version
  },

  -- Deps
  'https://github.com/MunifTanjim/nui.nvim',
  'https://github.com/ColinKennedy/mega.logging',
  'https://github.com/ColinKennedy/mega.cmdparse',

  -- Optional deps
  'https://github.com/MeanderingProgrammer/render-markdown.nvim',
  'https://github.com/hrsh7th/nvim-cmp',
  'https://github.com/Kaiser-Yang/blink-cmp-avante', -- autocompletion for blink.cmp
  'https://github.com/nvim-tree/nvim-web-devicons', -- or 'echasnovski/mini.icons'
  'https://github.com/HakonHarnes/img-clip.nvim',
  'https://github.com/folke/snacks.nvim', -- for modern input UI
})

-- Config customizations
require('avante').setup({})
```

</details>

<details>

  <summary><a href="https://github.com/lumen-oss/rocks.nvim">rocks.nvim</a></summary>

Run `:Rocks install avante.nvim` then add to your init.lua:

```lua
require('avante').setup()
```

</details>

<details>

  <summary>vim-plug</summary>

```vim

call plug#begin()

" Deps
Plug 'MunifTanjim/nui.nvim'
Plug 'ColinKennedy/mega.logging'
Plug 'ColinKennedy/mega.cmdparse'
Plug 'MeanderingProgrammer/render-markdown.nvim'

" Optional deps
Plug 'hrsh7th/nvim-cmp'
Plug 'Kaiser-Yang/blink-cmp-avante' " autocompletion for blink.cmp
Plug 'nvim-tree/nvim-web-devicons' "or Plug 'echasnovski/mini.icons'
Plug 'HakonHarnes/img-clip.nvim'
Plug 'folke/snacks.nvim' " for modern input UI

" Yay, pass source=true if you want to build from source
Plug 'yetone/avante.nvim', { 'branch': 'main', 'do': 'make' }

call plug#end()

autocmd! User avante.nvim
lua << EOF
require('avante').setup({})
EOF
```

</details>

<details>

  <summary><a href="https://github.com/echasnovski/mini.deps">mini.deps</a></summary>

```lua
local add, later, now = MiniDeps.add, MiniDeps.later, MiniDeps.now

add({
  source = 'yetone/avante.nvim',
  monitor = 'main',
  depends = {
    'MunifTanjim/nui.nvim',
    'ColinKennedy/mega.logging',
    'ColinKennedy/mega.cmdparse',
    'echasnovski/mini.icons'
  },
  hooks = { post_checkout = function() vim.cmd('make') end }
})
--- optional
add({ source = 'hrsh7th/nvim-cmp' })
add({ source = 'Kaiser-Yang/blink-cmp-avante' })
add({ source = 'HakonHarnes/img-clip.nvim' })
add({ source = 'MeanderingProgrammer/render-markdown.nvim' })

later(function() require('render-markdown').setup({...}) end)
later(function()
  require('img-clip').setup({...}) -- config img-clip
  require("avante").setup({...}) -- config for avante.nvim
end)
```

</details>

<details>

  <summary><a href="https://github.com/nix-community/home-manager">Home Manager</a></summary>

```nix
programs.neovim = {
  plugins = [
    {
      plugin = pkgs.vimPlugins.avante-nvim;
      type = "lua";
      config = ''
              require("avante").setup()
      ''; # or builtins.readFile ./plugins/avante.lua
    }
  ];
};
```

</details>

<details>

  <summary><a href="https://nix-community.github.io/nixvim/plugins/avante/index.html">Nixvim</a></summary>

```nix
  plugins.avante.enable = true;
  plugins.avante.settings = {
    # setup options here
  };
```

</details>

<details>

  <summary>Lua</summary>

```lua
-- deps:
require('cmp').setup ({
  -- use recommended settings from above
})
require('img-clip').setup ({
  -- use recommended settings from above
})
require('render-markdown').setup ({
  -- use recommended settings from above
})
require('avante').setup({
  -- Example: Using snacks.nvim as input provider
  input = {
    provider = "snacks", -- "native" | "snacks"
    provider_opts = {
      -- Snacks input configuration
      title = "Avante Input",
      icon = " ",
      placeholder = "Enter your API key...",
    },
  },
  -- Your other config here!
})
```

</details>

> [!IMPORTANT]
>
> `avante.nvim` is currently only compatible with Neovim 0.11.0 or later. Please ensure that your Neovim version meets these requirements before proceeding.

> [!NOTE]
>
> When loading the plugin synchronously, we recommend `require`ing it sometime after your colorscheme.

> [!NOTE]
>
> Recommended **Neovim** options:
>
> ```lua
> -- views can only be fully collapsed with the global statusline
> vim.opt.laststatus = 3
> ```

> [!TIP]
>
> Any rendering plugins that support markdown should work with Avante as long as you add the supported filetype `Avante`. See <https://github.com/yetone/avante.nvim/issues/175> and [this comment](https://github.com/yetone/avante.nvim/issues/175#issuecomment-2313749363) for more information.

## Configuration

You can configure avante using a global variable:

```lua
vim.g.avante = {
  provider = "claude",
  behaviour = {
    auto_suggestions = false,
  },
}

```


You can also pass options directly to `setup()`:

```lua
require("avante").setup({
  provider = "claude",
  behaviour = {
    auto_suggestions = false,
  },
})
```

If both are used, options passed to `setup()` override values from `vim.g.avante`.

<details>
<summary>Default configuration</summary>

_See [config.lua#L9](./lua/avante/config.lua) for the up to date full default configuration_

```lua
{
  ---@alias Provider "claude" | "openai" | "azure" | "gemini" | "cohere" | "copilot" | string
  ---@type Provider
  provider = "claude", -- The provider used in Aider mode or in the planning phase of Cursor Planning Mode
  ---@alias Mode "agentic" | "legacy"
  ---@type Mode
  mode = "agentic", -- The default mode for interaction. "agentic" uses tools to automatically generate code, "legacy" uses the old planning method to generate code.
  -- WARNING: Since auto-suggestions are a high-frequency operation and therefore expensive,
  -- currently designating it as `copilot` provider is dangerous because: https://github.com/yetone/avante.nvim/issues/1048
  -- Of course, you can reduce the request frequency by increasing `suggestion.debounce`.
  -- Follow the current API provider; when chat uses an ACP agent, use a separate API provider for suggestions.
  auto_suggestions_provider = function(current_provider_name)
    local config = require("avante.config")
    return config.acp_providers[current_provider_name] and config.auto_suggestions_acp_provider or current_provider_name
  end,
  -- Read by the default function above when the current chat provider is an ACP agent in acp_providers.
  -- Set to an API provider name in providers, such as "ollama" or "openai".
  -- Example: the ACP agent handles chat requests; Ollama provides inline code suggestions.
  -- Default: nil. Suggestions are skipped for ACP chats with a one-time warning when this is unset.
  -- auto_suggestions_acp_provider = "ollama",
  -- A string pins suggestions to that provider; custom functions control selection and must return a provider name.
  -- auto_suggestions_provider = "ollama",
  providers = {
    claude = {
      endpoint = "https://api.anthropic.com",
      model = "claude-sonnet-5-5",
      extra_request_body = {
        max_tokens = 4096,
      },
    },
  },
  ---Specify the special dual_boost mode
  ---1. enabled: Whether to enable dual_boost mode. Default to false.
  ---2. first_provider: The first provider to generate response. Default to "openai".
  ---3. second_provider: The second provider to generate response. Default to "claude".
  ---4. prompt: The prompt to generate response based on the two reference outputs.
  ---5. timeout: Timeout in milliseconds. Default to 60000.
  ---How it works:
  --- When dual_boost is enabled, avante will generate two responses from the first_provider and second_provider respectively. Then use the response from the first_provider as provider1_output and the response from the second_provider as provider2_output. Finally, avante will generate a response based on the prompt and the two reference outputs, with the default Provider as normal.
  ---Note: This is an experimental feature and may not work as expected.
  dual_boost = {
    enabled = false,
    first_provider = "openai",
    second_provider = "claude",
    prompt = "Based on the two reference outputs below, generate a response that incorporates elements from both but reflects your own judgment and unique perspective. Do not provide any explanation, just give the response directly. Reference Output 1: [{{provider1_output}}], Reference Output 2: [{{provider2_output}}]",
    timeout = 60000, -- Timeout in milliseconds
  },
  behaviour = {
    auto_suggestions = false, -- Experimental stage
    auto_set_highlight_group = true,
    auto_set_keymaps = true,
    auto_apply_diff_after_generation = false,
    support_paste_from_clipboard = false,
    minimize_diff = true, -- Whether to remove unchanged lines when applying a code block
    enable_token_counting = true, -- Whether to enable token counting. Default to true.
    show_token_usage = false, -- Whether to show per-turn token usage summaries. Default to false.
    auto_add_current_file = true, -- Whether to automatically add the current file when opening a new chat. Default to true.
    add_dropped_files_to_context = true, -- Add files dropped onto the terminal (pasted as paths in the input, e.g. with kitty) to the context. Default to true.
    auto_approve_tool_permissions = true, -- Default: auto-approve all tools (no prompts)
    -- Examples:
    -- auto_approve_tool_permissions = false,                -- Show permission prompts for all tools
    -- auto_approve_tool_permissions = {"bash", "str_replace"}, -- Auto-approve specific tools only
    ---@type "popup" | "inline_buttons"
    confirmation_ui_style = "inline_buttons",
    --- Whether to automatically open files and navigate to lines when ACP agent makes edits
    ---@type boolean
    acp_follow_agent_locations = true,
  },
  prompt_logger = { -- logs prompts to disk (timestamped, for replay/debugging)
    enabled = true, -- toggle logging entirely
    log_dir = vim.fn.stdpath("cache") .. "/avante_prompts", -- directory where logs are saved
    fortune_cookie_on_success = false, -- shows a random fortune after each logged prompt (requires `fortune` installed)
    next_prompt = {
      normal = "<C-n>", -- load the next (newer) prompt log in normal mode
      insert = "<C-n>",
    },
    prev_prompt = {
      normal = "<C-p>", -- load the previous (older) prompt log in normal mode
      insert = "<C-p>",
    },
  },
  mappings = {
    --- @class AvanteConflictMappings
    diff = {
      ours = "co",
      theirs = "ct",
      all_theirs = "ca",
      both = "cb",
      cursor = "cc",
      next = "]x",
      prev = "[x",
    },
    suggestion = {
      accept = "<M-l>",
      next = "<M-]>",
      prev = "<M-[>",
      dismiss = "<C-]>",
    },
    jump = {
      next = "]]",
      prev = "[[",
    },
    submit = {
      normal = "<CR>",
      insert = "<C-s>",
    },
    cancel = {
      normal = { "<C-c>", "<Esc>", "q" },
      insert = { "<C-c>" },
    },
    sidebar = {
      apply_all = "A",
      apply_cursor = "a",
      retry_user_request = "r",
      edit_user_request = "e",
      switch_windows = "<Tab>",
      reverse_switch_windows = "<S-Tab>",
      remove_file = "d",
      add_file = "@",
      close = { "<Esc>", "q" },
      close_from_input = nil, -- e.g., { normal = "<Esc>", insert = "<C-d>" }
    },
  },
  selection = {
    enabled = true,
    hint_display = "delayed",
  },
  windows = {
    ---@type "right" | "left" | "top" | "bottom"
    position = "right", -- the position of the sidebar
    wrap = true, -- similar to vim.o.wrap
    width = 30, -- default % based on available width
    sidebar_header = {
      enabled = true, -- true, false to enable/disable the header
      align = "center", -- left, center, right for title
      rounded = true,
    },
    spinner = {
      editing = { "⡀", "⠄", "⠂", "⠁", "⠈", "⠐", "⠠", "⢀", "⣀", "⢄", "⢂", "⢁", "⢈", "⢐", "⢠", "⣠", "⢤", "⢢", "⢡", "⢨", "⢰", "⣰", "⢴", "⢲", "⢱", "⢸", "⣸", "⢼", "⢺", "⢹", "⣹", "⢽", "⢻", "⣻", "⢿", "⣿" },
      generating = { "·", "✢", "✳", "∗", "✻", "✽" }, -- Spinner characters for the 'generating' state
      thinking = { "🤯", "🙄" }, -- Spinner characters for the 'thinking' state
    },
    input = {
      prefix = "> ",
      height = 8, -- Height of the input window in vertical layout
    },
    edit = {
      border = "rounded",
      start_insert = true, -- Start insert mode when opening the edit window
    },
    ask = {
      floating = false, -- Open the 'AvanteAsk' prompt in a floating window
      start_insert = true, -- Start insert mode when opening the ask window
      border = "rounded",
      ---@type "ours" | "theirs"
      focus_on_apply = "ours", -- which diff to focus after applying
    },
  },
  highlights = {
    ---@type AvanteConflictHighlights
    diff = {
      current = "DiffText",
      incoming = "DiffAdd",
    },
  },
  --- @class AvanteConflictUserConfig
  diff = {
    autojump = true,
    ---@type string | fun(): any
    list_opener = "copen",
    --- Override the 'timeoutlen' setting while hovering over a diff (see :help timeoutlen).
    --- Helps to avoid entering operator-pending mode with diff mappings starting with `c`.
    --- Disable by setting to -1.
    override_timeoutlen = 500,
  },
  suggestion = {
    debounce = 600,
    throttle = 600,
  },
}
```

</details>

<details>
  <summary>Lua</summary>

```lua
      selector = {
        --- @alias avante.SelectorProvider "native" | "fzf_lua" | "mini_pick" | "snacks" | "telescope" | fun(selector: avante.ui.Selector): nil
        --- @type avante.SelectorProvider
        provider = "fzf",
        -- Options override for custom providers
        provider_opts = {},
      }
```

To create a customized selector provider, you can specify a customized function to launch a picker to select items and pass the selected items to the `on_select` callback.

```lua
      selector = {
        ---@param selector avante.ui.Selector
        provider = function(selector)
          local items = selector.items ---@type avante.ui.SelectorItem[]
          local title = selector.title ---@type string
          local on_select = selector.on_select ---@type fun(selected_item_ids: string[]|nil): nil

          --- your customized picker logic here
        end,
      }
```

### Input Provider Configuration

Avante.nvim supports multiple user input providers (like for API key entry). You can configure which provider to use:

<details>
  <summary>Native Input Provider (Default)</summary>

```lua
{
  input = {
    provider = "native", -- Uses vim.ui.input
    provider_opts = {},
  }
}
```

</details>

<details>
  <summary>Snacks.nvim Input Provider (Recommended)</summary>

For modern, feature-rich input UI:

```lua
{
  input = {
    provider = "snacks",
    provider_opts = {
      -- Additional snacks.input options
      title = "Avante Input",
      icon = " ",
    },
  }
}
```

You'll need to install snacks.nvim:

```lua
-- With lazy.nvim
{ "folke/snacks.nvim" }
```

</details>

<details>
  <summary>Custom Input Provider</summary>

To create a customized input provider, you can specify a function:

```lua
{
  input = {
    ---@param input avante.ui.Input
    provider = function(input)
      local title = input.title ---@type string
      local default = input.default ---@type string
      local conceal = input.conceal ---@type boolean
      local on_submit = input.on_submit ---@type fun(result: string|nil): nil

      --- your customized input logic here
    end,
  }
}
```

</details>

Choose a selector other that native, the default as that currently has an issue
For lazyvim users copy the full config for blink.cmp from the website or extend the options

```lua
      compat = {
        "avante_commands",
        "avante_mentions",
        "avante_files",
      }
```

For other users just add a custom provider

### Available Completion Sources

Avante.nvim provides several completion sources that can be integrated with blink.cmp:

#### Mentions (`@` trigger)

Mentions allow you to quickly reference specific features or add files to the chat context:

- `@codebase` - Enable project context and repository mapping
- `@diagnostics` - Enable diagnostics information
- `@file` - Open file selector to add files to chat context
- `@quickfix` - Add files from quickfix list to chat context
- `@buffers` - Add open buffers to chat context

#### Slash Commands (`/` trigger)

Built-in slash commands for common operations (see `:help avante-slashcommands`):

- `/help` - Show help message with available commands
- `/init` - Initialize AGENTS.md based on current project
- `/clear` - Clear chat history
- `/new` - Start a new chat
- `/compact` - Compact history messages to save tokens
- `/usage` - Estimate the current context breakdown (or show agent-reported usage for ACP providers)
- `/lines <start>-<end> <question>` - Ask about specific lines
- `/commit` - Generate commit message for changes

#### Shortcuts (`#` trigger)

Shortcuts provide quick access to predefined prompt templates. You can customize these in your config:

```lua
{
  shortcuts = {
    {
      name = "refactor",
      description = "Refactor code with best practices",
      details = "Automatically refactor code to improve readability, maintainability, and follow best practices while preserving functionality",
      prompt = "Please refactor this code following best practices, improving readability and maintainability while preserving functionality."
    },
    {
      name = "test",
      description = "Generate unit tests",
      details = "Create comprehensive unit tests covering edge cases, error scenarios, and various input conditions",
      prompt = "Please generate comprehensive unit tests for this code, covering edge cases and error scenarios."
    },
    -- Add more custom shortcuts...
  }
}
```

When you type `#refactor` in the input, it will automatically be replaced with the corresponding prompt text.

### Configuration Example

Here's a complete blink.cmp configuration example with all Avante sources:

```lua
      default = {
        ...
        "avante_commands",
        "avante_mentions",
        "avante_shortcuts",
        "avante_files",
      }
```

```lua
      providers = {
        avante_commands = {
          name = "avante_commands",
          module = "blink.compat.source",
          score_offset = 90, -- show at a higher priority than lsp
          opts = {},
        },
        avante_files = {
          name = "avante_files",
          module = "blink.compat.source",
          score_offset = 100, -- show at a higher priority than lsp
          opts = {},
        },
        avante_mentions = {
          name = "avante_mentions",
          module = "blink.compat.source",
          score_offset = 1000, -- show at a higher priority than lsp
          opts = {},
        },
        avante_shortcuts = {
          name = "avante_shortcuts",
          module = "blink.compat.source",
          score_offset = 1000, -- show at a higher priority than lsp
          opts = {},
        }
        ...
    }
```

</details>

### MCP integration

You can integrate MCP functionality for Avante through `mcphub.nvim`.
For detailed documentation, please refer to [mcphub.nvim](https://ravitemer.github.io/mcphub.nvim/extensions/avante.html).


### 3rd party plugins

Avante.nvim can be extended to work with other plugins by using its extension modules:
- [`nvim-tree`](https://github.com/nvim-tree/nvim-tree.lua)
- neotree

See [the wiki](https://github.com/yetone/avante.nvim/wiki/plugin%E2%80%90integrations) for details.

### Highlight Groups

| Highlight Group             | Description                                   | Notes                                        |
| --------------------------- | --------------------------------------------- | -------------------------------------------- |
| AvanteTitle                 | Title                                         |                                              |
| AvanteReversedTitle         | Used for rounded border                       |                                              |
| AvanteSubtitle              | Selected code title                           |                                              |
| AvanteReversedSubtitle      | Used for rounded border                       |                                              |
| AvanteThirdTitle            | Prompt title                                  |                                              |
| AvanteReversedThirdTitle    | Used for rounded border                       |                                              |
| AvanteConflictCurrent       | Current conflict highlight                    | Default to `Config.highlights.diff.current`  |
| AvanteConflictIncoming      | Incoming conflict highlight                   | Default to `Config.highlights.diff.incoming` |
| AvanteConflictCurrentLabel  | Current conflict label highlight              | Default to shade of `AvanteConflictCurrent`  |
| AvanteConflictIncomingLabel | Incoming conflict label highlight             | Default to shade of `AvanteConflictIncoming` |
| AvantePopupHint             | Usage hints in popup menus                    |                                              |
| AvanteInlineHint            | The end-of-line hint displayed in visual mode |                                              |
| AvantePromptInput           | The body highlight of the prompt input        |                                              |
| AvantePromptInputBorder     | The border highlight of the prompt input      | Default to `NormalFloat`                     |

See [highlights.lua](./lua/avante/highlights.lua) for more information

## Usage

### Basic Functionality

With `behaviour.show_token_usage = true`, each completed conversation turn shows reported token usage, including tool-call continuations, separated from the reply by a blank line.
The Usage heading is followed by Total, Input, Output, Cached, and Reasoning on separate lines.
Total is uncached input + output, and Input excludes cached reads, matching Codex's counting convention.
Cached includes the cache hit rate (cached / total input) to two decimal places when all requests report both counters and total input is greater than zero.
Cache writes are not shown separately; reasoning is included in output tokens.
Missing counters show `not reported`; counters available for only some requests show `(partial)`.
Uncached input and Total require cache-read counts; partial totals include only requests with all required counters.
The summary is saved in chat history and excluded from subsequent model input.
Summaries are hidden by default, including those in saved history; token tracking continues.

> [!IMPORTANT]
>
> For most consistency between neovim session, it is recommended to set the environment variables in your shell file.
> By default, `Avante` will prompt you at startup to input the API key for the provider you have selected.
>
> **Scoped API Keys (Recommended for Isolation)**
>
> Avante supports scoped API keys, allowing you to isolate API keys specifically for Avante without affecting other applications. Simply prefix any API key with `AVANTE_`:
>
> ```sh
> # Scoped keys (recommended)
> export AVANTE_ANTHROPIC_API_KEY=your-claude-api-key
> export AVANTE_OPENAI_API_KEY=your-openai-api-key
> export AVANTE_AZURE_OPENAI_API_KEY=your-azure-api-key
> export AVANTE_GEMINI_API_KEY=your-gemini-api-key
> export AVANTE_CO_API_KEY=your-cohere-api-key
> export AVANTE_AIHUBMIX_API_KEY=your-aihubmix-api-key
> export AVANTE_MOONSHOT_API_KEY=your-moonshot-api-key
> ```
>
> **Global API Keys **
>
> You can use the traditional global API keys if you prefer:
>
> For Claude:
>
> ```sh
> export ANTHROPIC_API_KEY=your-api-key
> ```
>
> For OpenAI:
>
> ```sh
> export OPENAI_API_KEY=your-api-key
> ```
>
> For Azure OpenAI:
>
> ```sh
> export AZURE_OPENAI_API_KEY=your-api-key
> ```
>
> For Amazon Bedrock:
>
> You can specify the `BEDROCK_KEYS` environment variable to set credentials. When this variable is not specified, bedrock will use the default AWS credentials chain (see below).
>
> ```sh
> export BEDROCK_KEYS=aws_access_key_id,aws_secret_access_key,aws_region[,aws_session_token]
> ```
>
> Note: The aws_session_token is optional and only needed when using temporary AWS credentials
>
> Alternatively Bedrock tries to resolve AWS credentials using the [Default Credentials Provider Chain](https://docs.aws.amazon.com/cli/v1/userguide/cli-chap-authentication.html).
> This means you can have credentials e.g. configured via the AWS CLI, stored in your ~/.aws/profile, use AWS SSO etc.
> In this case `aws_region` and optionally `aws_profile` should be specified via the bedrock config, e.g.:
>
> ```lua
> bedrock = {
>   model = "us.anthropic.claude-sonnet-4-6",
>   aws_profile = "bedrock",
>   aws_region = "us-east-1",
> },
> ```
>
> Bedrock authentication is handled by the AWS Rust SDK. Profiles, environment credentials, IAM roles, SSO, explicit `BEDROCK_KEYS`, and Bedrock bearer tokens are supported without invoking the AWS CLI.

1. Open a code file in Neovim.
2. Use the `:AvanteAsk` command to query the AI about the code.
3. Review the AI's suggestions.
4. Apply the recommended changes directly to your code with a simple command or key binding.

**Note**: The plugin is still under active development, and both its functionality and interface are subject to significant changes. Expect some rough edges and instability as the project evolves.

### Key Bindings

The following key bindings are available for use with `avante.nvim`:

| Key Binding                               | Description                            |
| ----------------------------------------- | -------------------------------------- |
| **Sidebar**                               |                                        |
| <kbd>]</kbd><kbd>p</kbd>                  | next prompt                            |
| <kbd>[</kbd><kbd>p</kbd>                  | previous prompt                        |
| <kbd>A</kbd>                              | apply all                              |
| <kbd>a</kbd>                              | apply cursor                           |
| <kbd>r</kbd>                              | retry user request                     |
| <kbd>e</kbd>                              | edit user request                      |
| <kbd>&lt;Tab&gt;</kbd>                    | switch windows                         |
| <kbd>&lt;S-Tab&gt;</kbd>                  | reverse switch windows                 |
| <kbd>i</kbd>                              | focus input                            |
| <kbd>d</kbd>                              | remove file                            |
| <kbd>@</kbd>                              | add file                               |
| <kbd>q</kbd>                              | close sidebar                          |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>a</kbd> | show sidebar                           |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>t</kbd> | toggle sidebar visibility              |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>r</kbd> | refresh sidebar                        |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>f</kbd> | switch sidebar focus                   |
| **Suggestion**                            |                                        |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>?</kbd> | select model                           |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>n</kbd> | new ask                                |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>e</kbd> | edit selected blocks                   |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>S</kbd> | stop current AI request                |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>h</kbd> | select between chat histories          |
| <kbd>&lt;M-l&gt;</kbd>                    | accept suggestion                      |
| <kbd>&lt;M-]&gt;</kbd>                    | next suggestion                        |
| <kbd>&lt;M-[&gt;</kbd>                    | previous suggestion                    |
| <kbd>&lt;C-]&gt;</kbd>                    | dismiss suggestion                     |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>d</kbd> | toggle debug mode                      |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>s</kbd> | toggle suggestion display              |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>R</kbd> | toggle repomap                         |
| **Files**                                 |                                        |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>c</kbd> | add current buffer to selected files   |
| <kbd>Leader</kbd><kbd>a</kbd><kbd>B</kbd> | add all buffer files to selected files |
| **Diff**                                  |                                        |
| <kbd>c</kbd><kbd>o</kbd>                  | choose ours                            |
| <kbd>c</kbd><kbd>t</kbd>                  | choose theirs                          |
| <kbd>c</kbd><kbd>a</kbd>                  | choose all theirs                      |
| <kbd>c</kbd><kbd>b</kbd>                  | choose both                            |
| <kbd>c</kbd><kbd>c</kbd>                  | choose cursor                          |
| <kbd>]</kbd><kbd>x</kbd>                  | move to next conflict                  |
| <kbd>[</kbd><kbd>x</kbd>                  | move to previous conflict              |
| **Confirm**                               |                                        |
| <kbd>Ctrl</kbd><kbd>w</kbd><kbd>f</kbd>   | focus confirm window                   |
| <kbd>c</kbd>                              | confirm code                           |
| <kbd>r</kbd>                              | confirm response                       |
| <kbd>i</kbd>                              | confirm input                          |

> [!NOTE]
>
> If you are using `lazy.nvim`, then all keymap here will be safely set, meaning if `<leader>aa` is already binded, then avante.nvim won't bind this mapping.
> In this case, user will be responsible for setting up their own. See [notes on keymaps](https://github.com/yetone/avante.nvim/wiki#keymaps-and-api-i-guess) for more details.


### Commands

| Command                            | Description                                                                                                 | Examples                                            |
| ---------------------------------- | ----------------------------------------------------------------------------------------------------------- | --------------------------------------------------- |
| `:AvanteAsk [question] [position]` | Ask AI about your code. Optional `position` set window position and `ask` enable/disable direct asking mode | `:AvanteAsk position=right Refactor this code here` |
| `:AvanteBuild [source=true\|false] [--version {version}]` | Build dependencies; version defaults to `lua/avante/version.lua`. Use `--help` for details. | `:AvanteBuild --version v0.4.3` |
| `:AvanteChat`                      | Start a chat session with AI about your codebase. Default is `ask`=false                                    |                                                     |
| `:AvanteChatNew`                   | Start a new chat session. The current chat can be re-opened with the chat session selector                  |                                                     |
| `:Avante resume`                   | Opens a picker for your previous chat sessions (`:AvanteHistory` is a deprecated alias)                      |                                                     |
| `:Avante acp modes`                | Switches ACP mode (`:AvanteACPModes` is a deprecated alias)                                                  |                                                     |
| `:Avante acp models`               | Switches ACP model (`:AvanteACPModels` is a deprecated alias)                                                |                                                     |
| `:Avante acp sessions`             | Lists the current ACP agent's sessions (including ones started in its CLI) and resumes the selected one     |                                                     |
| `:AvanteClear`                     | Clear the chat history for your current chat session                                                        |                                                     |
| `:AvanteEdit`                      | Edit the selected code blocks                                                                               |                                                     |
| `:AvanteFocus`                     | Switch focus to/from the sidebar                                                                            |                                                     |
| `:AvanteRefresh`                   | Refresh all Avante windows                                                                                  |                                                     |
| `:AvanteStop`                      | Stop the current AI request                                                                                 |                                                     |
| `:AvanteSwitchProvider [--save] [--acp {true|false}] [filter]`   | Switch AI provider; `--save` persists the choice, `--acp true` (default) includes ACP providers; `--acp false` hides them, and `filter` prefills the selector input                                           |                                                     |
| `:AvanteShowRepoMap`               | Show repo map for project's structure                                                                       |                                                     |
| `:Avante toggle`                   | Toggle the Avante sidebar (`:AvanteToggle` is a deprecated alias)                                             |                                                     |
| `:AvanteModels [--all] [--no-cache] [--timeout ms] [query]` | Show model list; `--no-cache` fetches fresh lists, `--timeout` overrides the list timeout in milliseconds, and `query` prefills the selector |                                                     |


## Fast Apply

Fast Apply is a feature that enables instant code edits with high accuracy by leveraging specialized models. It replicates Cursor's instant apply functionality, allowing for seamless code modifications without the typical delays associated with traditional code generation.

<details>
<summary>Fast Apply configuration and usage</summary>


### Purpose and Benefits

Fast Apply addresses the common pain point of slow code application in AI-assisted development. Instead of waiting for a full language model to process and apply changes, Fast Apply uses a specialized "apply model" that can quickly and accurately merge code edits with 96-98% accuracy at speeds of 2500-4500+ tokens per second.

Key benefits:

- **Instant application**: Code changes are applied immediately without noticeable delays
- **High accuracy**: Specialized models achieve 96-98% accuracy for code edits
- **Seamless workflow**: Maintains the natural flow of development without interruptions
- **Large context support**: Handles up to 16k tokens for both input and output

### Configuration

To enable Fast Apply, you need to:

1. **Enable Fast Apply in your configuration**:

   ```lua
     behaviour = {
       enable_fastapply = true,  -- Enable Fast Apply feature
     },
     -- ... other configuration
   ```

2. **Get your Morph API key**:
   Go to [morphllm.com](https://morphllm.com/api-keys) and create an account and get the API key.

3. **Set your Morph API key**:

   ```bash
   export MORPH_API_KEY="your-api-key"
   ```

4. **Change Morph model**:
   ```lua
   providers = {
     morph = {
       model = "morph-v3-large",
     },
   }
   ```

### Model Options

Morph provides different models optimized for different use cases:

| Model            | Speed             | Accuracy | Context Limit |
| ---------------- | ----------------- | -------- | ------------- |
| `morph-v3-fast`  | 4500+ tok/sec     | 96%      | 16k tokens    |
| `morph-v3-large` | 2500+ tok/sec     | 98%      | 16k tokens    |
| `auto`           | 2500-4500 tok/sec | 98%      | 16k tokens    |

### How It Works

When Fast Apply is enabled and a Morph provider is configured, avante.nvim will:

1. Use the `edit_file` tool for code modifications instead of traditional tools
2. Send the original code, edit instructions, and update snippet to the Morph API
3. Receive the fully merged code back from the specialized apply model
4. Apply the changes directly to your files with high accuracy

The process uses a specialized prompt format that includes:

- `<instructions>`: Clear description of what changes to make
- `<code>`: The original code content
- `<update>`: The specific changes using truncation markers (`// ... existing code ...`)

This approach ensures that the apply model can quickly and accurately merge your changes without the overhead of full code generation.

</details>

## Provider Authentication

Providers that support subscription authentication can be signed in with `:Avante PROVIDER login` and signed out with `:Avante PROVIDER logout`. See `:help avante-commands` and `:help avante-providers` for supported providers and configuration.

## ACP Support

Avante.nvim supports the [Agent Client Protocol (ACP)](https://agentclientprotocol.com/overview/introduction), enabling seamless integration with AI agents that follow this standardized communication protocol. ACP provides a unified way for AI agents to interact with development environments, offering enhanced capabilities for code editing, file operations, and tool execution.

ACP protocol handling and stdio process management use the [official Rust SDK][acp-rust-sdk]. The required native module is included in release artifacts and is built with the other native dependencies when running `:AvanteBuild source=true`.

Cancellation also works while the agent connects or loads a session. During a prompt, Avante waits up to two seconds for cancellation to complete, then terminates an unresponsive connection. Reconnecting to the same provider preserves the saved session when the agent supports loading it.

Pending events are buffered without a capacity limit until Neovim consumes them; large outputs or slow consumption can increase memory usage.

Avante provides a set of default providers (codex, gemini, claude-code,...), but users can also create their own providers. Providers are configured in the `acp_providers` section of your configuration:
See `:h avante-acp` and [Custom Providers](https://github.com/yetone/avante.nvim/wiki/Custom-providers) for more information.

## RAG Service

Avante provides a RAG service, which is a tool for obtaining the required context for the AI to generate the codes. By default, it is not enabled. You can enable it this way:

### Rag installation

1. It can be built with nix via `nix build .#ragService`.
2. or with [uv](https://docs.astral.sh/uv/). For instance:
```
uv venv
source .venv/bin/activate
uv pip install --editable py/rag-service
```

### Nix Docker image

On Linux, the flake provides a Docker image with Neovim, this checkout of Avante
(including its native libraries and required plugins), and the RAG service:

```sh
nix build .#dockerImage
docker load -i result
docker run --rm -it \
  -e MISTRAL_API_KEY \    # replace with the provider secret you intend to use
  -v "$PWD:/workspace" \  # to keep editor state between runs
  avante-nvim:latest
```

### RAG configuration

```lua
  rag_service = { -- RAG Service configuration
    enabled = false, -- Enables the RAG service
    url = "http://localhost:20250", -- Base URL used to communicate with the RAG service
    runner = "docker", -- Runner for the RAG service (can use docker or native)
    llm = { -- Language Model (LLM) configuration for RAG service
      provider = "openai", -- LLM provider
      endpoint = "https://api.openai.com/v1", -- LLM API endpoint
      api_key = "OPENAI_API_KEY", -- Environment variable name for the LLM API key
      model = "gpt-4o-mini", -- LLM model name
      extra = nil, -- Additional configuration options for LLM
    },
    embed = { -- Embedding model configuration for RAG service
      provider = "openai", -- Embedding provider
      endpoint = "https://api.openai.com/v1", -- Embedding API endpoint
      api_key = "OPENAI_API_KEY", -- Environment variable name for the embedding API key
      model = "text-embedding-3-large", -- Embedding model name
      extra = {
        max_embedding_tokens = 512, -- Maximum tokens per chunk sent to the embedding model
      },
    },
  },
```


### RAG usage

Manage the configured service with `:Avante rag {start,stop,status}`.

Use `:Avante rag query How does authentication work?` to query the current project.

The RAG Service can currently configure the LLM and embedding models separately. In the `llm` and `embed` configuration blocks, you can set the following fields:

- `provider`: Model provider (e.g., "openai", "ollama", "dashscope", and "openrouter")
- `endpoint`: API endpoint
- `api_key`: Environment variable name for the API key
- `model`: Model name
- `extra`: Additional configuration options

For detailed configuration of different model providers, you can run --help of RAG the python executable [here](./py/rag-service/README.md).

The default runner uses Docker. Set `runner = "native"` to use the native runner,
which expects the `avante-rag-service` executable to be in `PATH`. You can also supply
a function receiving the merged RAG config.
Custom functions must start the service asynchronously at the configured URL and return;
Avante polls readiness and registers the project. API-key fields remain environment-variable
names, and the function handles its own credential validation. See `:h avante-rag-service`
for an example. Custom runners use local file URIs. Stopping retains the process lookup
for `/tmp/avante-rag-service`; include that data path in your process arguments.

Set `vim.g.avante.rag_service.url` to configure the service address; the URL and port
helpers read this global setting directly. It defaults to `http://localhost:20250`.
Its port is used for Nix startup and
Docker's published host port (the container still listens on port 20250).
URLs without an explicit port use 80 for HTTP or 443 for HTTPS. Requests preserve
the configured host and any base path; trailing slashes are removed before appending API paths.
<details>

  <summary>Docker specific instructions</summary>

NOTE: docker aspects have not been tested with recent RAG changes. Open an issue
if you want to start the rag through docker

`host_mount` is the path that will be mounted to the container, and the default is the home directory. The mount is required
for the RAG service to access the files in the host machine. It is up to the user to decide if you want to mount the whole
`/` directory, just the project directory, or the home directory. If you plan using avante and RAG event for projects
stored outside your home directory, you will need to set the `host_mount` to the root directory of your file system.

Docker mounts your home directory read-only by default. The `rag_service.host_mount`,
`rag_service.image`, and `rag_service.docker_extra_args` options are deprecated;
please remove them from your config. Existing values remain supported during the deprecation period.

After changing the rag_service configuration, you need to manually delete the rag_service container to ensure the new configuration is used: `docker rm -fv avante-rag-service`
</details>


## Tools

See `:h avante-tools` for an exhaustive documentation.

### Add your own tools

See `:h avante-custom-tools`.

### Disable Tools

Avante enables tools by default, but some LLM models do not support tools. You can disable tools by setting `disable_tools = true` for the provider. For example:

```lua
providers = {
  claude = {
    endpoint = "https://api.anthropic.com",
    model = "claude-sonnet-5-5",
    disable_tools = true, -- disable tools!
    extra_request_body = {
      max_tokens = 4096,
    }
  }
}
```

In case you want to ban some tools to avoid its usage (like Claude 3.7 overusing the python tool) you can disable just specific tools

```lua
{
  disabled_tools = { "run_python" },
}
```

Tool list

> dispatch_agent, glob, rag_search, run_python, git_diff, git_commit, ls, grep,
> delete_tool_use_messages, read_todos, write_todos, read_file_toplevel_symbols,
> str_replace, view, write_to_file, insert, undo_edit, read_global_file,
> write_global_file, move_path, copy_path, delete_path, create_dir, think,
> get_diagnostics, bash, attempt_completion, edit_file, web_search_keenable, fetch,
> read_definitions

### Web Search Engines

Keenable web search is enabled by default and works without an API key.
Disable it via `disabled_tools = { "web_search_keenable" }`.
Other search tools can be enabled via `custom_tools`.

Search queries are sent to Keenable and are subject to its [data policy](https://docs.keenable.ai/data-privacy) and [rate limits](https://docs.keenable.ai/rate-limits).

<details>
<summary>Keep searching when Keenable returns HTTP 429 or no sources</summary>

To retry the same query in one tool call, enable the following custom tool
in your Avante options. This requires a version with the built-in
`web_search_keenable` tool. Keenable receives the query first, using its normal
configuration. Only a 429 or a successful search with no URLs sends the query
to Exa's public MCP service, then to Parallel's public MCP service if needed.
The fallback uses [WebRouter](https://github.com/Nimbleway/webrouter), with
provider credential discovery disabled. It needs direct HTTPS access.

It runs with the `python3` on your `PATH`, which needs Python 3.11+ with
WebRouter installed (`pip install webrouter`). Installing and managing that
environment is up to you.

```lua
disabled_tools = { "web_search_keenable" },
custom_tools = function()
  local native = require("avante.llm_tools.web_search").web_search_keenable
  local tool = vim.deepcopy(native)
  tool.name = "web_search_with_fallback"
  tool.description = "Search the web with Keenable and a keyless fallback"
  local python = vim.fn.exepath("python3")
  local search = [[
import json
import sys
from web_router import WebRouter

config = {"auto": {"chain": ["exa-mcp", "parallel-mcp"]}}
with WebRouter(use_environment=False, provider_config=config) as router:
    reply = router.search(sys.stdin.read(), max_results=5, data_apis=False, timeout=35)
print(json.dumps([
    {"title": row.title, "url": str(row.url), "snippet": row.description or ""}
    for row in reply.results
]))
]]
  tool.func = function(input, opts)
    return native.func(input, vim.tbl_extend("force", opts, {
      on_complete = function(result, err)
        local empty = not err and (result == "[]" or result == "")
        if not empty and err ~= "Search returned HTTP status 429" then
          return opts.on_complete(result, err)
        end
        if python == "" then
          return opts.on_complete(nil, "python3 with WebRouter was not found on PATH")
        end
        local tmp = vim.fn.fnamemodify(vim.fn.tempname(), ":h")
        vim.system({ python, "-P", "-c", search }, {
          stdin = input.query, text = true, timeout = 40000,
          clear_env = true, cwd = tmp, env = { HOME = vim.env.HOME },
        }, vim.schedule_wrap(function(proc)
          if proc.code ~= 0 or proc.signal ~= 0 then
            return opts.on_complete(nil, "WebRouter fallback failed")
          end
          opts.on_complete(proc.stdout, nil)
        end))
      end,
    }))
  end
  return { tool }
end,
```

The tool returns the usual title, URL and snippet for each source. Use Avante's
`fetch` tool on the chosen URL to read the page.

</details>

Avante's tools include some web search engines, currently support:

- [Tavily](https://tavily.com/)
- [SerpApi - Search API](https://serpapi.com/)
- [SearchAPI](https://www.searchapi.io/)
- Google's [Programmable Search Engine](https://developers.google.com/custom-search/v1/overview)
- [Kagi](https://help.kagi.com/kagi/api/search.html)
- [Brave Search](https://api-dashboard.search.brave.com/app/documentation/web-search/get-started)
- [Firecrawl](https://docs.firecrawl.dev/features/search?utm_source=avante&utm_medium=integration)
- [Context.dev](https://docs.context.dev/api-reference/web-scraping/search)
- [Serply](https://serply.io)
- [Outcrawl](https://outcrawl.ai/docs/search/overview)
- [Sofya](https://sofya.co/docs)
- [SpecStream](https://specstream.ai/search-api)
- [SearXNG](https://searxng.github.io/searxng/)
- [Keenable](https://keenable.ai/) (works without an API key)
- [Parallel](https://docs.parallel.ai/search-api/search-quickstart)

Each engine is exposed as its own tool (`web_search_tavily`, `web_search_serpapi`,
`web_search_searchapi`, `web_search_google`, `web_search_kagi`, `web_search_brave`,
`web_search_firecrawl`, `web_search_context`, `web_search_serply`, `web_search_outcrawl`, `web_search_sofya`, `web_search_specstream`, `web_search_searxng`, `web_search_keenable` and `web_search_parallel`). Shared settings remain under `web_search_engine`:

```lua
web_search_engine = {
  proxy = nil, -- proxy support, e.g., http://127.0.0.1:7890
}
```

Environment variables required for providers:

- Tavily: `TAVILY_API_KEY`
- SerpApi: `SERPAPI_API_KEY`
- SearchAPI: `SEARCHAPI_API_KEY`
- Google:
  - `GOOGLE_SEARCH_API_KEY` as the [API key](https://developers.google.com/custom-search/v1/overview)
  - `GOOGLE_SEARCH_ENGINE_ID` as the [search engine](https://programmablesearchengine.google.com) ID
- Kagi: `KAGI_API_KEY` as the [API Token](https://kagi.com/settings?p=api)
- Brave Search: `BRAVE_API_KEY` as the [API key](https://api-dashboard.search.brave.com/app/keys)
- Firecrawl: `FIRECRAWL_API_KEY` as the [API key](https://www.firecrawl.dev/app/api-keys?utm_source=avante&utm_medium=integration)
- Context.dev: `CONTEXT_DEV_API_KEY`; Highlights are enabled by default
- Serply: `SERPLY_API_KEY` as the [API key](https://serply.io)
- Outcrawl: `OUTCRAWL_API_KEY` as the [API key](https://outcrawl.ai/docs/account/api-keys)
- Sofya: `SOFYA_API_KEY` as the [API key](https://sofya.co/dashboard)
- SpecStream: `SPECSTREAM_API_KEY` as the [API key](https://specstream.ai/search-api)
- SearXNG: `SEARXNG_API_URL` as the [API URL](https://docs.searxng.org/dev/search_api.html)
- Keenable: optional `KEENABLE_API_KEY`; without it the free public endpoint is used
- Parallel: `PARALLEL_API_KEY` as the [API key](https://platform.parallel.ai/settings?tab=api-keys)

## Custom prompts

By default, `avante.nvim` provides three different modes to interact with: `planning`, `editing`, and `suggesting`, followed with three different prompts per mode.

- `planning`: Used with `require("avante").toggle()` on sidebar
- `editing`: Used with `require("avante").edit()` on selection codeblock
- `suggesting`: Used with `require("avante").get_suggestion():suggest()` on Tab flow.
- `cursor-planning`: Used with `require("avante").toggle()` on Tab flow, but only when cursor planning mode is enabled.

Users can customize the system prompts via `Config.system_prompt` or `Config.override_prompt_dir`.

`Config.system_prompt` allows you to set a global system prompt. We recommend calling this in a custom Autocmds depending on your need:

```lua
vim.api.nvim_create_autocmd("User", {
  pattern = "ToggleMyPrompt",
  callback = function() require("avante.config").override({system_prompt = "MY CUSTOM SYSTEM PROMPT"}) end,
})

vim.keymap.set("n", "<leader>am", function() vim.api.nvim_exec_autocmds("User", { pattern = "ToggleMyPrompt" }) end, { desc = "avante: toggle my prompt" })
```

`Config.override_prompt_dir` allows you to specify a directory containing your own custom prompt templates, which will override the built-in templates. This is useful if you want to maintain a set of custom prompts outside of your Neovim configuration. It can be a string representing the directory path, or a function that returns a string representing the directory path.

```lua
-- Example: Override with prompts from a specific directory
require("avante").setup({
  override_prompt_dir = vim.fn.expand("~/.config/nvim/avante_prompts"),
})

-- Example: Override with prompts from a function (dynamic directory)
require("avante").setup({
  override_prompt_dir = function()
    -- Your logic to determine the prompt directory
    return vim.fn.expand("~/.config/nvim/my_dynamic_prompts")
  end,
})
```

> [!WARNING]
>
> If you customize `base.avanterules`, please ensure that `{% block custom_prompt %}{% endblock %}` and `{% block extra_prompt %}{% endblock %}` exist, otherwise the entire plugin may become unusable.
> If you are unsure about the specific reasons or what you are doing, please do not override the built-in prompts. The built-in prompts work very well.

If you wish to custom prompts for each mode, `avante.nvim` will check for project root based on the given buffer whether it contains
the following patterns: `*.{mode}.avanterules`.

The rules for root hierarchy:

- lsp workspace folders
- lsp root_dir
- root pattern of filename of the current buffer
- root pattern of cwd

You can also configure custom directories for your `avanterules` files using the `rules` option:

```lua
require('avante').setup({
  rules = {
    project_dir = '.avante/rules', -- relative to project root, can also be an absolute path
    global_dir = '~/.config/avante/rules', -- absolute path
  },
})
```

The loading priority is as follows:

1.  `rules.project_dir`
2.  `rules.global_dir`
3.  Project root

<details>

  <summary>Example folder structure for custom prompt</summary>

If you have the following structure:

```bash
.
├── .git/
├── typescript.planning.avanterules
├── snippets.editing.avanterules
├── suggesting.avanterules
└── src/

```

- `typescript.planning.avanterules` will be used for `planning` mode
- `snippets.editing.avanterules` will be used for `editing` mode
- `suggesting.avanterules` will be used for `suggesting` mode.

</details>

> [!important]
>
> `*.avanterules` is a jinja template file, in which will be rendered using [minijinja](https://github.com/mitsuhiko/minijinja). See [templates](https://github.com/yetone/avante.nvim/blob/main/lua/avante/templates) for example on how to extend current templates.

## TODOs

- [x] Chat with the selected block
- [x] Edit the selected block
- [x] Smart Tab (Cursor Flow)
- [x] Chat with project (You can use `@codebase` to chat with the whole project)
- [ ] improve security aspects, document sandboxing approach
- [ ] make RAG service more accessible
- [ ] better debugging capabilities (for prompts notably)
- [ ] provide an helper to report bugs more effectively
- [ ] Better codebase indexing

## Roadmap

- **Enhanced AI Interactions**: Improve the depth of AI analysis and recommendations for more complex coding scenarios.
- **LSP + Tree-sitter + LLM Integration**: Integrate with LSP and Tree-sitter and LLM to provide more accurate and powerful code suggestions and analysis.

## FAQ

### Get notified when LLM answers

You can react to LLM answer completion, for instance you can send system notifications
when avante is ready for your next input:

```
vim.api.nvim_create_autocmd({ 'User' }, {
    pattern = 'AvanteViewBufferUpdated',
    desc = 'notify user when LLM answered',
    callback = function()
        vim.notify('Got an answer')
    end,
})
```

### How to disable agentic mode?

Avante.nvim provides two interaction modes:

- **`agentic`** (default): Uses AI tools to automatically generate and apply code changes
- **`legacy`**: Uses the traditional planning method without automatic tool execution

To disable agentic mode and switch to legacy mode, update your configuration:

```lua
{
  mode = "legacy", -- Switch from "agentic" to "legacy"
  -- ... your other configuration options
}
```

**What's the difference?**

- **Agentic mode**: AI can automatically execute tools like file operations, bash commands, web searches, etc. to complete complex tasks
- **Legacy mode**: AI provides suggestions and plans but requires manual approval for all actions

**When should you use legacy mode?**

- If you prefer more control over what actions the AI takes
- If you're concerned about security with automatic tool execution
- If you want to manually review each step before applying changes
- If you're working in a sensitive environment where automatic code changes aren't desired

You can also disable specific tools while keeping agentic mode enabled by configuring `disabled_tools`:

```lua
{
  mode = "agentic",
  disabled_tools = { "bash", "run_python" }, -- Disable specific tools
  -- ... your other configuration options
}
```

## Contributing

Contributions to avante.nvim are welcome! If you're interested in helping out, please feel free to submit pull requests or open issues.

See [wiki](https://github.com/yetone/avante.nvim/wiki) for more recipes and tricks and [./CONTRIBUTING.md] to setup a local development environment.

## Acknowledgments

We would like to express our heartfelt gratitude to the contributors of the following open-source projects, whose code has provided invaluable inspiration and reference for the development of avante.nvim:

| Nvim Plugin                                                           | License            | Functionality                 | Location                                                                                                                               |
| --------------------------------------------------------------------- | ------------------ | ----------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| [git-conflict.nvim](https://github.com/akinsho/git-conflict.nvim)     | No License         | Diff comparison functionality | [lua/avante/diff.lua](https://github.com/yetone/avante.nvim/blob/main/lua/avante/diff.lua)                                             |
| [ChatGPT.nvim](https://github.com/jackMort/ChatGPT.nvim)              | Apache 2.0 License | Calculation of tokens count   | [lua/avante/utils/tokens.lua](https://github.com/yetone/avante.nvim/blob/main/lua/avante/utils/tokens.lua)                             |
| [img-clip.nvim](https://github.com/HakonHarnes/img-clip.nvim)         | MIT License        | Clipboard image support       | [lua/avante/clipboard.lua](https://github.com/yetone/avante.nvim/blob/main/lua/avante/clipboard.lua)                                   |
| [codecompanion.nvim](https://github.com/olimorris/codecompanion.nvim) | MIT License        | Secrets logic support         | [lua/avante/providers/init.lua](https://github.com/yetone/avante.nvim/blob/main/lua/avante/providers/init.lua)                         |
| [aider](https://github.com/paul-gauthier/aider)                       | Apache 2.0 License | Planning mode user prompt     | [lua/avante/templates/planning.avanterules](https://github.com/yetone/avante.nvim/blob/main/lua/avante/templates/planning.avanterules) |

The high quality and ingenuity of these projects' source code have been immensely beneficial throughout our development process. We extend our sincere thanks and respect to the authors and contributors of these projects. It is the selfless dedication of the open-source community that drives projects like avante.nvim forward.

## Business Sponsors

<table>
  <tr>
    <td align="center">
      <a href="https://s.kiiro.ai/r/ylVbT6" target="_blank">
        <img height="80" src="https://github.com/user-attachments/assets/1abd8ede-bd98-4e6e-8ee0-5a661b40344a" alt="Meshy AI" /><br/>
        <strong>Meshy AI</strong>
        <div>&nbsp;</div>
        <div>The #1 AI 3D Model Generator for Creators</div>
      </a>
    </td>
    <td align="center">
      <a href="https://sessionman.dev/?utm_source=github&amp;utm_medium=sponsorship&amp;utm_campaign=avante.nvim" target="_blank">
        <img height="80" src="doc/assets/sessionman.svg" alt="SessionMan" /><br/>
        <strong>SessionMan</strong>
        <div>&nbsp;</div>
        <div>Switch coding agents. Keep your session.</div>
      </a>
    </td>
  </tr>
</table>

## License

avante.nvim is licensed under the Apache 2.0 License. For more details, please refer to the [LICENSE](./LICENSE) file.

## Star History

<p align="center">
  <a target="_blank" href="https://star-history.dera.page/#avante-corp/avante.nvim&Date">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://star-history.dera.page/svg?repos=avante-corp/avante.nvim&type=Date&theme=dark">
      <img alt="NebulaGraph Data Intelligence Suite(ngdi)" src="https://star-history.dera.page/svg?repos=avante-corp/avante.nvim&type=Date">
    </picture>
  </a>
</p>


[acp-rust-sdk]: https://github.com/agentclientprotocol/rust-sdk
