---@mod avante-tools avante tools
---@brief [[
---
--- Agentic mode enables tool use. If a model does not support tools, disable
--- them for that provider with:
--->lua
---   vim.g.avante = {
---     providers = {
---       claude = {
---         disable_tools = true,
---       },
---     },
---   })
---<
---
---You can see enabled tools with:
---
--->lua
---   vim.print(require'avante.llm_tools'.get_tool_names())
---<
---
---See |avante-custom-tools| on how to add your own tools.
---
---Keenable web search is enabled by default and works without an API key.
---Disable it via `disabled_tools = { "web_search_keenable" }`.
---Other search tools can be enabled via `custom_tools`.
---
---You can disable tools like this:
--->lua
---  vim.g.avante = {
---   disabled_tools = { "run_python" }
---  }
---<
---@brief ]]
---@tag avante-tools-builtins
---@brief [[
--- Built-in tool names include:
--->
---   dispatch_agent, glob, rag_search, run_python, git_diff, git_commit, ls, grep,
---   delete_tool_use_messages, read_todos, write_todos, read_file_toplevel_symbols,
---   str_replace, view, write_to_file, insert, undo_edit, read_global_file,
---   write_global_file, move_path, copy_path, delete_path, create_dir, think,
---   get_diagnostics, bash, attempt_completion, edit_file, web_search_keenable, fetch,
---   read_definitions
---<
---
---@brief ]]
---@mod avante-custom-tools Custom tools
---@brief [[
---Custom tools can run shell commands, scripts, or Lua functions.
---Set `defer_loading = true` on a tool to omit its schema from the initial
---request. The model can call `tool_search` with a keyword to load up to five
---matching tools for the rest of the current turn. If `tool_search` is disabled
---or already defined, all tools are included as usual.
---
--->lua
---   vim.g.avante = {
---     custom_tools = {
---       -- adds a builtin (but disabled by default) web search_google tool
---       require'avante.llm_tools.web_search'.web_search_google,
---       -- Here's an example of a custom tool that runs Go unit tests:
---       {
---         name = "run_go_tests",
---         description = "Run Go unit tests and return results",
---         param = {
---           type = "table",
---           fields = {
---             {
---               name = "target",
---               description = "Package or directory to test",
---               type = "string",
---               optional = true,
---             },
---           },
---         },
---         returns = {
---           {
---             name = "result",
---             description = "Test output",
---             type = "string",
---           },
---         },
---         func = function(params)
---           local target = params.target or "./..."
---           return vim.system({ "go", "test", "-v", target }, { text = true }):wait().stdout
---         end,
---       },
---     },
---   }
---<
---@brief ]]
---

local Utils = require("avante.utils")
local Config = require("avante.config")
local Helpers = require("avante.llm_tools.helpers")

local M = {}

---@type AvanteLLMToolFunc<{ path: string }>
---Read the top-level symbols of a file in current project scope.
---It can be used to extract information about functions, types, constants, and other symbols that are defined at the top level of a file.
function M.read_file_toplevel_symbols(input, opts)
  local on_log = opts.on_log
  local RepoMap = require("avante.repo_map")
  local abs_path = Utils.filesystem.resolve_project_path(input.path)
  if not Helpers.has_permission_to_access(abs_path) then return "", "No permission to access path: " .. abs_path end
  if on_log then on_log("path: " .. abs_path) end
  if not Utils.filesystem.exists(abs_path) then return "", "File does not exists: " .. abs_path end
  local filetype = RepoMap.get_ts_lang(abs_path)
  local repo_map_lib = RepoMap._init_repo_map_lib()
  if not repo_map_lib then return "", "Failed to load avante_repo_map" end
  local lines = Utils.read_file_from_buf_or_disk(abs_path)
  local content = lines and table.concat(lines, "\n") or ""
  local definitions = filetype and repo_map_lib.stringify_definitions(filetype, content) or ""
  return definitions, nil
end

---@type AvanteLLMToolFunc<avante.tools.EditorInput>
function M.str_replace_editor(input, opts)
  if input.command == "undo_edit" then return require("avante.llm_tools.undo_edit").func(input, opts) end
  return M.str_replace_based_edit_tool(input, opts)
end

---@type AvanteLLMToolFunc<avante.tools.EditorInput>
function M.str_replace_based_edit_tool(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  if not input.command then return false, "command not provided" end
  if on_log then on_log("command: " .. input.command) end
  if not on_complete then return false, "on_complete not provided" end
  local abs_path = Utils.filesystem.resolve_project_path(input.path)
  if not Helpers.has_permission_to_access(abs_path) then return false, "No permission to access path: " .. abs_path end
  if input.command == "view" then
    local view = require("avante.llm_tools.view")
    local input_ = { path = input.path }
    if input.view_range then
      local start_line, end_line = unpack(input.view_range)
      input_.start_line = start_line
      input_.end_line = end_line
    end
    return view(input_, opts)
  end
  if input.command == "str_replace" then
    if input.new_str == nil and input.file_text ~= nil then
      input.new_str = input.file_text
      input.file_text = nil
    end
    return require("avante.llm_tools.str_replace").func(input, opts)
  end
  if input.command == "create" then return require("avante.llm_tools.create").func(input, opts) end
  if input.command == "insert" then return require("avante.llm_tools.insert").func(input, opts) end
  return false, "Unknown command: " .. input.command
end

---@type AvanteLLMToolFunc<{ abs_path: string }>
---Read the contents of a file in the global scope if the file content is not already in context
function M.read_global_file(input, opts)
  local on_log = opts.on_log
  local abs_path = vim.fs.abspath(input.abs_path)
  if Helpers.is_ignored(abs_path) then return "", "This file is ignored: " .. abs_path end
  if on_log then on_log("path: " .. abs_path) end
  local file = io.open(abs_path, "r")
  if not file then return "", "file not found: " .. abs_path end
  local content = file:read("*a")
  file:close()
  return content, nil
end

---@type AvanteLLMToolFunc<{ abs_path: string, content: string }>
function M.write_global_file(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  local abs_path = vim.fs.abspath(input.abs_path)
  if Helpers.is_ignored(abs_path) then return false, "This file is ignored: " .. abs_path end
  if on_log then on_log("path: " .. abs_path) end
  if on_log then on_log("content: " .. input.content) end
  if not on_complete then return false, "on_complete not provided" end
  Helpers.confirm("Are you sure you want to write to the file: " .. abs_path, function(ok)
    if not ok then
      on_complete(false, "User canceled")
      return
    end
    local file = io.open(abs_path, "w")
    if not file then
      on_complete(false, "file not found: " .. abs_path)
      return
    end
    file:write(input.content)
    file:close()
    on_complete(true, nil)
  end, nil, opts.session_ctx, "write_global_file")
end

---@type AvanteLLMToolFunc<{ source_path: string, destination_path: string }>
function M.move_path(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  local abs_path = Utils.filesystem.resolve_project_path(input.source_path)
  if not Helpers.has_permission_to_access(abs_path) then return false, "No permission to access path: " .. abs_path end
  if not Utils.filesystem.exists(abs_path) then return false, "The source path not found: " .. abs_path end
  local new_abs_path = Utils.filesystem.resolve_project_path(input.destination_path)
  if on_log then on_log(abs_path .. " -> " .. new_abs_path) end
  if not Helpers.has_permission_to_access(new_abs_path) then
    return false, "No permission to access path: " .. new_abs_path
  end
  if Utils.filesystem.exists(new_abs_path) then
    return false, "The destination path already exists: " .. new_abs_path
  end
  if not on_complete then return false, "on_complete not provided" end
  Helpers.confirm(
    "Are you sure you want to move the path: " .. abs_path .. " to: " .. new_abs_path,
    function(ok, reason)
      if not ok then
        on_complete(false, "User declined, reason: " .. (reason or "unknown"))
        return
      end
      local renamed, err = vim.uv.fs_rename(abs_path, new_abs_path)
      if not renamed then
        on_complete(false, err)
        return
      end
      on_complete(true, nil)
    end,
    nil,
    opts.session_ctx,
    "move_path"
  )
end

---@type AvanteLLMToolFunc<{ source_path: string, destination_path: string }>
function M.copy_path(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  local abs_path = Utils.filesystem.resolve_project_path(input.source_path)
  if not Helpers.has_permission_to_access(abs_path) then return false, "No permission to access path: " .. abs_path end
  if not Utils.filesystem.exists(abs_path) then return false, "The source path not found: " .. abs_path end
  local new_abs_path = Utils.filesystem.resolve_project_path(input.destination_path)
  if not Helpers.has_permission_to_access(new_abs_path) then
    return false, "No permission to access path: " .. new_abs_path
  end
  if Utils.filesystem.exists(new_abs_path) then
    return false, "The destination path already exists: " .. new_abs_path
  end
  if not on_complete then return false, "on_complete not provided" end
  Helpers.confirm(
    "Are you sure you want to copy the path: " .. abs_path .. " to: " .. new_abs_path,
    function(ok, reason)
      if not ok then
        on_complete(false, "User declined, reason: " .. (reason or "unknown"))
        return
      end
      if on_log then on_log("Copying path: " .. abs_path .. " to " .. new_abs_path) end
      ---@type boolean?, string?
      local copied, copy_err
      if vim.fn.isdirectory(abs_path) == 1 then
        copied, copy_err = Utils.filesystem.copy_dir(abs_path, new_abs_path, { hidden = false })
      else
        copied, copy_err =
          vim.uv.fs_copyfile(abs_path, new_abs_path, { excl = true, ficlone = false, ficlone_force = false })
      end
      if not copied then
        on_complete(false, "Failed to copy all files from: " .. abs_path .. ": " .. tostring(copy_err))
        return
      end
      on_complete(true, nil)
    end,
    nil,
    opts.session_ctx,
    "copy_path"
  )
end

---@type AvanteLLMToolFunc<{ path: string }>
function M.delete_path(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  local abs_path = Utils.filesystem.resolve_project_path(input.path)
  if not Helpers.has_permission_to_access(abs_path) then return false, "No permission to access path: " .. abs_path end
  if not Utils.filesystem.exists(abs_path) then return false, "Path not found: " .. abs_path end
  if not on_complete then return false, "on_complete not provided" end
  Helpers.confirm("Are you sure you want to delete the path: " .. abs_path, function(ok, reason)
    if not ok then
      on_complete(false, "User declined, reason: " .. (reason or "unknown"))
      return
    end
    if on_log then on_log("Deleting path: " .. abs_path) end
    local removed, err = pcall(vim.fs.rm, abs_path, { recursive = true })
    if not removed then
      on_complete(false, tostring(err))
      return
    end
    on_complete(true, nil)
  end, nil, opts.session_ctx, "delete_path")
end

---@type AvanteLLMToolFunc<{ path: string }>
function M.create_dir(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  local abs_path = Utils.filesystem.resolve_project_path(input.path)
  if not Helpers.has_permission_to_access(abs_path) then return false, "No permission to access path: " .. abs_path end
  if Utils.filesystem.exists(abs_path) then return false, "Directory already exists: " .. abs_path end
  if not on_complete then return false, "on_complete not provided" end
  Helpers.confirm("Are you sure you want to create the directory: " .. abs_path, function(ok, reason)
    if not ok then
      on_complete(false, "User declined, reason: " .. (reason or "unknown"))
      return
    end
    if on_log then on_log("Creating directory: " .. abs_path) end
    vim.fn.mkdir(abs_path, "p")
    on_complete(true, nil)
  end, nil, opts.session_ctx, "create_dir")
end

---@type AvanteLLMToolFunc<{ url: string }>
---Fetch markdown from a url using our rust libraries
function M.fetch(input, opts)
  local on_log = opts.on_log
  if on_log then on_log("url: " .. input.url) end
  local Html2Md = require("avante.html2md")
  local res, err = Html2Md.fetch_md(input.url)
  if err then return nil, err end
  return res, nil
end

---@type AvanteLLMToolFunc<{ scope?: string }>
function M.git_diff(input, opts)
  local on_log = opts.on_log
  local git_cmd = vim.fn.exepath("git")
  if git_cmd == "" then return nil, "Git command not found" end
  local project_root = Utils.get_project_root()
  if not project_root then return nil, "Not in a git repository" end

  -- Check if we're in a git repository
  local repo_check = vim.system({ git_cmd, "rev-parse", "--git-dir" }, { text = true, cwd = project_root }):wait()
  if repo_check.code ~= 0 then return nil, repo_check.stderr or "Not a git repository" end

  -- Get the diff
  local scope = input.scope
  local cmd = { git_cmd, "diff", "--cached", "--" }
  if scope and scope ~= vim.NIL and scope ~= "" then table.insert(cmd, scope) end
  if on_log then on_log("Running command: " .. table.concat(cmd, " ")) end
  local result = vim.system(cmd, { text = true, cwd = project_root }):wait()
  if result.code ~= 0 then
    return nil, string.format("git diff failed (exit %d): %s", result.code, result.stderr or "")
  end

  if result.stdout == "" then
    -- Remove --cached to get unstaged changes when there are no staged changes.
    table.remove(cmd, 3)
    if on_log then on_log("No staged changes. Running command: " .. table.concat(cmd, " ")) end
    result = vim.system(cmd, { text = true, cwd = project_root }):wait()
    if result.code ~= 0 then
      return nil, string.format("git diff failed (exit %d): %s", result.code, result.stderr or "")
    end
  end

  if result.stdout == "" then return nil, "No changes detected" end

  return result.stdout, nil
end

---@type AvanteLLMToolFunc<{ message: string, scope?: string }>
function M.git_commit(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete

  local git_cmd = vim.fn.exepath("git")
  if git_cmd == "" then return false, "Git command not found" end
  local project_root = Utils.get_project_root()
  if not project_root then return false, "Not in a git repository" end

  -- Check if we're in a git repository
  local git_dir = vim.system({ "git", "rev-parse", "--git-dir" }, { text = true }):wait().stdout:gsub("\n", "")
  if git_dir == "" then return false, "Not a git repository" end

  -- First check if there are any changes to commit
  local status = vim.system({ "git", "status", "--porcelain" }, { text = true }):wait().stdout
  if status == "" then return false, "No changes to commit" end

  -- Get git user name and email
  local git_user = vim.system({ "git", "config", "user.name" }, { text = true }):wait().stdout:gsub("\n", "")
  local git_email = vim.system({ "git", "config", "user.email" }, { text = true }):wait().stdout:gsub("\n", "")

  -- Check if GPG signing is available and configured
  local has_gpg = false
  local signing_key = vim
    .system({ "git", "config", "--get", "user.signingkey" }, { text = true })
    :wait().stdout
    :gsub("\n", "")

  if signing_key ~= "" then
    -- Try to find gpg executable based on OS
    ---@type string
    local gpg_cmd
    if vim.fn.has("win32") == 1 then
      -- Check common Windows GPG paths
      gpg_cmd = vim.fn.exepath("gpg.exe") ~= "" and vim.fn.exepath("gpg.exe") or vim.fn.exepath("gpg2.exe")
    else
      -- Unix-like systems (Linux/MacOS)
      gpg_cmd = vim.fn.exepath("gpg") ~= "" and vim.fn.exepath("gpg") or vim.fn.exepath("gpg2")
    end

    if gpg_cmd ~= "" then
      -- Verify GPG is working
      has_gpg = vim.system({ gpg_cmd, "--version" }, { text = true }):wait().code == 0
    end
  end

  if on_log then on_log(string.format("GPG signing %s", has_gpg and "enabled" or "disabled")) end

  -- Prepare commit message
  ---@type string[]
  local commit_msg_lines = {}
  for line in input.message:gmatch("[^\r\n]+") do
    commit_msg_lines[#commit_msg_lines + 1] = line:gsub('"', '\\"')
  end
  commit_msg_lines[#commit_msg_lines + 1] = ""
  -- add Generated-by line using provider and model name
  if Config.behaviour and Config.behaviour.include_generated_by_commit_line then
    local provider_name = Config.provider or "unknown"
    local model_name = (Config.providers and Config.providers[provider_name] and Config.providers[provider_name].model)
      or "unknown"
    commit_msg_lines[#commit_msg_lines + 1] = string.format("Generated-by: %s/%s", provider_name, model_name)
  end
  if git_user ~= "" and git_email ~= "" then
    commit_msg_lines[#commit_msg_lines + 1] = string.format("Signed-off-by: %s <%s>", git_user, git_email)
  end

  -- Construct full commit message for confirmation
  local full_commit_msg = table.concat(commit_msg_lines, "\n")

  if not on_complete then return false, "on_complete not provided" end

  -- Confirm with user
  Helpers.confirm("Are you sure you want to commit with message:\n" .. full_commit_msg, function(ok, reason)
    if not ok then
      on_complete(false, "User declined, reason: " .. (reason or "unknown"))
      return
    end
    -- Stage changes if scope is provided
    if input.scope then
      local stage_cmd = { "git", "add", input.scope }
      if on_log then on_log("Staging files: " .. table.concat(stage_cmd, " ")) end
      local stage_result = vim.system(stage_cmd, { text = true }):wait()
      if stage_result.code ~= 0 then
        on_complete(false, "Failed to stage files: " .. stage_result.stderr)
        return
      end
    end

    -- Construct git commit command
    local cmd_parts = { "git", "commit" }
    -- Only add -S flag if GPG is available
    if has_gpg then table.insert(cmd_parts, "-S") end
    for _, line in ipairs(commit_msg_lines) do
      table.insert(cmd_parts, "-m")
      table.insert(cmd_parts, line)
    end
    local cmd = table.concat(cmd_parts, " ")

    -- Execute git commit
    if on_log then on_log("Running command: " .. cmd) end
    local result = vim.system(cmd_parts, { text = true }):wait()

    if result.code ~= 0 then
      on_complete(false, "Failed to commit: " .. result.stderr)
      return
    end

    on_complete(true, nil)
  end, nil, opts.session_ctx, "git_commit")
end

---@type AvanteLLMToolFunc<{ query: string }>
function M.rag_search(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  if not on_complete then return nil, "on_complete not provided" end
  if not Config.rag_service.enabled then return nil, "Rag service is not enabled" end
  if not input.query then return nil, "No query provided" end
  if on_log then on_log("query: " .. input.query) end
  local root = Utils.get_project_root()
  local uri = "file://" .. root
  if uri:sub(-1) ~= "/" then uri = uri .. "/" end
  local RagService = require("avante.rag_service")
  RagService.retrieve(
    uri,
    input.query,
    vim.schedule_wrap(function(resp, err)
      if err then
        on_complete(nil, err)
        return
      end
      on_complete(vim.json.encode(resp), nil)
    end)
  )
end

---@type AvanteLLMToolFunc<{ code: string, path: string, container_image?: string }>
---Runs python code via docker.
---Default container is python:3.14-slim-bookworm
function M.python(input, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  local abs_path = Utils.filesystem.resolve_project_path(input.path)
  if not Helpers.has_permission_to_access(abs_path) then return nil, "No permission to access path: " .. abs_path end
  if not Utils.filesystem.exists(abs_path) then return nil, "Path not found: " .. abs_path end
  if on_log then on_log("cwd: " .. abs_path) end
  if on_log then on_log("code:\n" .. input.code) end
  local container_image = input.container_image or "python:3.14-slim-bookworm"
  if not on_complete then return nil, "on_complete not provided" end
  Helpers.confirm(
    "Are you sure you want to run the following python code in the `"
      .. container_image
      .. "` container, in the directory: `"
      .. abs_path
      .. "`?\n"
      .. input.code,
    function(ok, reason)
      if not ok then
        on_complete(nil, "User declined, reason: " .. (reason or "unknown"))
        return
      end
      if vim.fn.executable("docker") == 0 then
        on_complete(nil, "Python tool via docker is not available to execute any code")
        return
      end

      ---@param result vim.SystemCompleted
      ---@return string? output
      ---@return string? error
      local function handle_result(result)
        if result.code ~= 0 then return nil, "Error: " .. (result.stderr or "Unknown error") end

        Utils.debug("output", result.stdout)
        return result.stdout, nil
      end
      vim.system(
        {
          "docker",
          "run",
          "--rm",
          "-v",
          abs_path .. ":" .. abs_path,
          "-w",
          abs_path,
          container_image,
          "python",
          "-c",
          input.code,
        },
        {
          text = true,
          cwd = abs_path,
        },
        vim.schedule_wrap(function(result)
          if not on_complete then return end
          local output, err = handle_result(result)
          on_complete(output, err)
        end)
      )
    end,
    nil,
    opts.session_ctx,
    "python"
  )
end

---@param user_input string
---@param history_messages AvanteLLMMessage[]
---@return AvanteLLMTool[]
function M.get_tools(user_input, history_messages)
  ---@type AvanteLLMTool[]|(fun(): AvanteLLMTool[])
  local custom_tools = Config.custom_tools
  if type(custom_tools) == "function" then
    custom_tools = custom_tools() --[=[@as AvanteLLMTool[]]=]
  end
  ---@type AvanteLLMTool[]
  local unfiltered_tools = vim.list_extend(vim.list_extend({}, M._tools), custom_tools)
  return Utils.iter(unfiltered_tools)
    :filter(
      ---@param tool AvanteLLMTool
      ---@return boolean
      function(tool)
        -- Always disable tools that are explicitly disabled
        if vim.tbl_contains(Config.disabled_tools, tool.name) then return false end
        if tool.enabled == nil then
          return true
        else
          return tool.enabled({ user_input = user_input, history_messages = history_messages })
        end
      end
    )
    :totable()
end

---Build the next provider tool list without changing the caller's catalog.
---@param tools AvanteLLMTool[]
---@param session_ctx? avante.SessionContext
---@return AvanteLLMTool[]
function M.resolve_deferred_tools(tools, session_ctx)
  -- Keep eager loading if search is disabled or a custom tool owns the name.
  if vim.tbl_contains(Config.disabled_tools, "tool_search") then return tools end
  local discovered = session_ctx and session_ctx.discovered_tools or {}
  ---@type AvanteLLMTool[], AvanteLLMTool[]
  local visible, deferred = {}, {}
  for _, tool in ipairs(tools) do
    if tool.name == "tool_search" then return tools end
    if tool.defer_loading and not discovered[tool.name] then
      table.insert(deferred, tool)
    else
      table.insert(visible, tool)
    end
  end
  if #deferred == 0 then return tools end

  ---@type AvanteLLMTool
  local search = {
    name = "tool_search",
    description = "Search additional tools by keyword in the name or description. Up to five matches become available on the next step.",
    param = {
      type = "table",
      fields = { { name = "query", type = "string", description = "A keyword or tool name" } },
    },
    returns = { { name = "tools", type = "string", description = "Names of matching tools" } },
    ---@param input { query: string }
    ---@param opts AvanteLLMToolFuncOpts
    func = function(input, opts)
      local query = type(input.query) == "string" and vim.trim(input.query):lower() or ""
      if query == "" then return nil, "Provide a non-empty search keyword" end

      local matches = {}
      for _, tool in ipairs(deferred) do
        local description = tool.get_description and tool.get_description() or tool.description or ""
        if tool.name:lower():find(query, 1, true) or description:lower():find(query, 1, true) then
          table.insert(matches, tool.name)
          if #matches == 5 then break end
        end
      end
      if #matches == 0 then return "No matching tools found. Try another keyword." end

      local ctx = opts.session_ctx
      ctx.discovered_tools = ctx.discovered_tools or {}
      for _, name in ipairs(matches) do
        ctx.discovered_tools[name] = true
      end
      return table.concat(matches, ", ")
    end,
  }
  table.insert(visible, search)
  return visible
end

---@brief Get all active tools' names
---@return string[]
function M.get_tool_names()
  ---@type AvanteLLMTool[]|(fun(): AvanteLLMTool[])
  local custom_tools = Config.custom_tools
  if type(custom_tools) == "function" then
    custom_tools = custom_tools() --[=[@as AvanteLLMTool[]]=]
  end
  ---@type AvanteLLMTool[]
  local unfiltered_tools = vim.list_extend(vim.list_extend({}, M._tools), custom_tools)
  local tool_names = {}
  for _, tool in ipairs(unfiltered_tools) do
    table.insert(tool_names, tool.name)
  end
  return tool_names
end

---@type AvanteLLMTool[]
M._tools = {
  require("avante.llm_tools.dispatch_agent"),
  require("avante.llm_tools.glob"),
  {
    name = "rag_search",
    enabled = function() return Config.rag_service.enabled and require("avante.rag_service").is_ready() end,
    description = "Use Retrieval-Augmented Generation (RAG) to search for relevant information from an external knowledge base or documents. This tool retrieves relevant context from a large dataset and integrates it into the response generation process, improving accuracy and relevance. Use it when answering questions that require factual knowledge beyond what the model has been trained on.",
    param = {
      type = "table",
      fields = {
        {
          name = "query",
          description = "Query to search",
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "result",
        description = "Result of the search",
        type = "string",
      },
      {
        name = "error",
        description = "Error message if the search was not successful",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "run_python",
    description = "Run python code in current project scope. Can't use it to read files or modify files.",
    param = {
      type = "table",
      fields = {
        {
          name = "code",
          description = "Python code to run",
          type = "string",
        },
        {
          name = "path",
          description = "Relative path to the project directory, as cwd",
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "result",
        description = "Python output",
        type = "string",
      },
      {
        name = "error",
        description = "Error message if the python code failed",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "git_diff",
    description = "Get git diff for generating commit message in current project scope",
    param = {
      type = "table",
      fields = {
        {
          name = "scope",
          description = "Scope for the git diff (e.g. specific files or directories)",
          type = "string",
          optional = true,
        },
      },
    },
    returns = {
      {
        name = "result",
        description = "Git diff output to be used for generating commit message",
        type = "string",
      },
      {
        name = "error",
        description = "Error message if the diff generation failed",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "git_commit",
    description = "Commit changes with the given commit message in current project scope",
    param = {
      type = "table",
      fields = {
        {
          name = "message",
          description = "Commit message to use",
          type = "string",
        },
        {
          name = "scope",
          description = "Scope for staging files (e.g. specific files or directories)",
          type = "string",
          optional = true,
        },
      },
    },
    returns = {
      {
        name = "success",
        description = "True if the commit was successful, false otherwise",
        type = "boolean",
      },
      {
        name = "error",
        description = "Error message if the commit failed",
        type = "string",
        optional = true,
      },
    },
  },
  require("avante.llm_tools.ls"),
  require("avante.llm_tools.grep"),
  require("avante.llm_tools.delete_tool_use_messages"),
  require("avante.llm_tools.read_todos"),
  require("avante.llm_tools.write_todos"),
  {
    name = "read_file_toplevel_symbols",
    description = [[Read the top-level symbols of a file in current project scope.

This tool is useful for understanding the structure of a file and extracting information about its contents. It can be used to extract information about functions, types, constants, and other symbols that are defined at the top level of a file.


<example>

Given the following file:
a.py:
```python
a = 1

class A:
  pass

def foo():
    return "bar"

def baz():
    return "qux"
```

The top-level symbols of "a.py":
[
  "a",
  "A",
  "foo",
  "baz"
]

Then you can use the "read_definitions" tool to retrieve the source code definitions of these symbols.

</example>]],
    param = {
      type = "table",
      fields = {
        {
          name = "path",
          description = "Relative path to the file in current project scope",
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "definitions",
        description = "Top-level symbols of the file",
        type = "string",
      },
      {
        name = "error",
        description = "Error message if the file was not read successfully",
        type = "string",
        optional = true,
      },
    },
  },
  require("avante.llm_tools.str_replace"),
  require("avante.llm_tools.view"),
  require("avante.llm_tools.write_to_file"),
  require("avante.llm_tools.insert"),
  require("avante.llm_tools.undo_edit"),
  {
    name = "read_global_file",
    description = "Read the contents of a file in the global scope. If the file content is already in the context, do not use this tool.",
    enabled = function(opts)
      if opts.user_input:match("@read_global_file") then return true end
      for _, message in ipairs(opts.history_messages) do
        if message.role == "user" then
          local content = message.content
          if type(content) == "string" and content:match("@read_global_file") then return true end
          if type(content) == "table" then
            for _, item in ipairs(content) do
              if type(item) == "string" and item:match("@read_global_file") then return true end
            end
          end
        end
      end
      return false
    end,
    param = {
      type = "table",
      fields = {
        {
          name = "abs_path",
          description = "Absolute path to the file in global scope",
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "content",
        description = "Contents of the file",
        type = "string",
      },
      {
        name = "error",
        description = "Error message if the file was not read successfully",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "write_global_file",
    description = "Write to a file in the global scope",
    enabled = function(opts)
      if opts.user_input:match("@write_global_file") then return true end
      for _, message in ipairs(opts.history_messages) do
        if message.role == "user" then
          local content = message.content
          if type(content) == "string" and content:match("@write_global_file") then return true end
          if type(content) == "table" then
            for _, item in ipairs(content) do
              if type(item) == "string" and item:match("@write_global_file") then return true end
            end
          end
        end
      end
      return false
    end,
    param = {
      type = "table",
      fields = {
        {
          name = "abs_path",
          description = "Absolute path to the file in global scope",
          type = "string",
        },
        {
          name = "content",
          description = "Content to write to the file",
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "success",
        description = "True if the file was written successfully, false otherwise",
        type = "boolean",
      },
      {
        name = "error",
        description = "Error message if the file was not written successfully",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "move_path",
    description = [[Moves or rename a file or directory in the project, and returns confirmation that the move succeeded.
If the source and destination directories are the same, but the filename is different, this performs a rename. Otherwise, it performs a move.

This tool should be used when it's desirable to move or rename a file or directory without changing its contents at all.]],
    param = {
      type = "table",
      fields = {
        {
          name = "source_path",
          description = [[The source path of the file or directory to move/rename.

<example>
If the project has the following files:

- directory1/a/something.txt
- directory2/a/things.txt
- directory3/a/other.txt

You can move the first file by providing a source_path of "directory1/a/something.txt"
</example>]],
          type = "string",
        },
        {
          name = "destination_path",
          description = [[The destination path where the file or directory should be moved/renamed to. If the paths are the same except for the filename, then this will be a rename.

<example>
To move "directory1/a/something.txt" to "directory2/b/renamed.txt", provide a destination_path of "directory2/b/renamed.txt"
</example>]],
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "success",
        description = "True if the file was renamed successfully, false otherwise",
        type = "boolean",
      },
      {
        name = "error",
        description = "Error message if the file was not renamed successfully",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "copy_path",
    description = [[Copies a file or directory from the project to a new location, and returns confirmation that the copy succeeded.

This tool should be used when it's desirable to copy a file or directory without changing its contents at all.]],
    param = {
      type = "table",
      fields = {
        {
          name = "source_path",
          description = [[The source path of the file or directory to copy.

<example>
If the project has the following files:

- directory1/a/something.txt
- directory2/a/things.txt
- directory3/a/other.txt

You can copy the first file by providing a source_path of "directory1/a/something.txt"
</example>]],
          type = "string",
        },
        {
          name = "destination_path",
          description = [[The destination path where the file or directory should be copied to.

<example>
To copy "directory1/a/something.txt" to "directory2/b/copied.txt", provide a destination_path of "directory2/b/copied.txt"
</example>]],
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "success",
        description = "True if the file was copied successfully, false otherwise",
        type = "boolean",
      },
      {
        name = "error",
        description = "Error message if the file was not copied successfully",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "delete_path",
    description = "Deletes the file or directory (and the directory's contents, recursively) at the specified path in the project, and returns confirmation of the deletion.",
    param = {
      type = "table",
      fields = {
        {
          name = "path",
          description = [[The path of the file or directory to delete.
<example>
If the project has the following files:

- directory1/a/something.txt
- directory2/a/things.txt
- directory3/a/other.txt

You can delete the first file by providing a path of "directory1/a/something.txt"
</example>
          ]],
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "success",
        description = "True if the file was deleted successfully, false otherwise",
        type = "boolean",
      },
      {
        name = "error",
        description = "Error message if the file was not deleted successfully",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "create_dir",
    description = "Create a new directory in current project scope",
    param = {
      type = "table",
      fields = {
        {
          name = "path",
          description = "Relative path to the project directory",
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "success",
        description = "True if the directory was created successfully, false otherwise",
        type = "boolean",
      },
      {
        name = "error",
        description = "Error message if the directory was not created successfully",
        type = "string",
        optional = true,
      },
    },
  },
  require("avante.llm_tools.think"),
  require("avante.llm_tools.get_diagnostics"),
  require("avante.llm_tools.bash"),
  require("avante.llm_tools.attempt_completion"),
  require("avante.llm_tools.edit_file"),
  require("avante.llm_tools.web_search").web_search_keenable,
  {
    name = "fetch",
    description = "Fetch markdown from a url",
    param = {
      type = "table",
      fields = {
        {
          name = "url",
          description = "Url to fetch markdown from",
          type = "string",
        },
      },
    },
    returns = {
      {
        name = "result",
        description = "Result of the fetch",
        type = "string",
      },
      {
        name = "error",
        description = "Error message if the fetch was not successful",
        type = "string",
        optional = true,
      },
    },
  },
  {
    name = "read_definitions",
    description = "Retrieves the complete source code definitions of any symbol (function, type, constant, etc.) from your codebase.",
    param = {
      type = "table",
      fields = {
        {
          name = "symbol_name",
          description = "The name of the symbol to retrieve the definition for",
          type = "string",
        },
        {
          name = "show_line_numbers",
          description = "Whether to show line numbers in the definitions",
          type = "boolean",
          optional = true,
          default = false,
        },
      },
    },
    returns = {
      {
        name = "definitions",
        description = "The source code definitions of the symbol",
        type = "string[]",
      },
      {
        name = "error",
        description = "Error message if the definition retrieval failed",
        type = "string",
        optional = true,
      },
    },
    ---@param input {symbol_name: string, show_line_numbers?: boolean}
    ---@param opts AvanteLLMToolFuncOpts
    ---@return string?, string?
    func = function(input, opts)
      local on_log = opts.on_log
      local on_complete = opts.on_complete
      local symbol_name = input.symbol_name
      local show_line_numbers = input.show_line_numbers
      if on_log then on_log("symbol_name: " .. vim.inspect(symbol_name)) end
      if on_log then on_log("show_line_numbers: " .. vim.inspect(show_line_numbers)) end
      if not symbol_name then return nil, "No symbol name provided" end
      local sidebar = require("avante").get()
      if not sidebar then return nil, "No sidebar" end
      local bufnr = sidebar.code.bufnr
      if not bufnr then return nil, "No bufnr" end
      if not vim.api.nvim_buf_is_valid(bufnr) then return nil, "Invalid bufnr" end
      if on_log then on_log("bufnr: " .. vim.inspect(bufnr)) end
      Utils.lsp.read_definitions(bufnr, symbol_name, show_line_numbers or false, function(definitions, error)
        local encoded_defs = vim.json.encode(definitions)
        if on_complete then on_complete(encoded_defs, error) end
      end)
      return nil, nil
    end,
  },
}

--- compatibility alias for old calls & tests
M.run_python = M.python

---@class avante.ProcessToolUseOpts
---@field session_ctx avante.SessionContext
---@field on_log? fun(tool_id: string, tool_name: string, log: string, state: AvanteLLMToolUseState): nil
---@field set_tool_use_store? fun(tool_id: string, key: string, value: any): nil
---@field on_complete? fun(result: string | nil, error: string | nil): nil
---@field is_cancelled? fun(): boolean
---@field streaming? boolean
---@field tool_use_id? string

---@param tools AvanteLLMTool[]
---@param tool_use AvanteLLMToolUse
---@param opts avante.ProcessToolUseOpts
---@return string | nil result
---@return string | nil error
function M.process_tool_use(tools, tool_use, opts)
  local on_log = opts.on_log
  local on_complete = opts.on_complete
  local is_cancelled = opts.is_cancelled or function() return false end
  local completed = false
  local function complete(result, err)
    if completed then return end
    completed = true
    if on_complete then on_complete(result, err) end
  end
  local project_root = opts.session_ctx and opts.session_ctx.project_root
  local project_changed = project_root and project_root ~= Utils.get_project_root()
  if project_changed then Utils.warn("Project changed; tool execution cancelled", { title = "Avante" }) end
  if is_cancelled() or project_changed then
    Utils.debug("Tool execution cancelled before starting: " .. tool_use.name)
    if on_complete then
      complete(nil, Helpers.CANCEL_TOKEN)
      return
    end
    return nil, Helpers.CANCEL_TOKEN
  end

  ---@type AvanteLLMToolFunc?
  local func
  if tool_use.name == "str_replace_editor" then
    func = M.str_replace_editor
  elseif tool_use.name == "str_replace_based_edit_tool" then
    func = M.str_replace_based_edit_tool
  else
    ---@type AvanteLLMTool?
    local tool = Utils.iter(tools):find(
      ---@param tool AvanteLLMTool
      ---@return boolean
      function(tool) return tool.name == tool_use.name end
    )
    if tool == nil then return nil, "This tool is not provided: " .. vim.inspect(tool_use.name) end
    func = tool.func or M[tool.name]
  end
  local input_json = tool_use.input
  if not func then return nil, "Tool not found: " .. tool_use.name end
  if on_log then on_log(tool_use.id, tool_use.name, "running tool", "running") end

  -- Set up a timer to periodically check for cancellation
  ---@type uv.uv_timer_t?
  local cancel_timer
  if on_complete and not opts.streaming then
    cancel_timer = vim.uv.new_timer()
    if cancel_timer then
      cancel_timer:start(
        100,
        100,
        vim.schedule_wrap(function()
          if is_cancelled() then
            Utils.debug("Tool execution cancelled during execution: " .. tool_use.name)
            if cancel_timer and not cancel_timer:is_closing() then
              cancel_timer:stop()
              cancel_timer:close()
            end
            complete(nil, Helpers.CANCEL_TOKEN)
          end
        end)
      )
    end
  end

  ---@param result string | nil | boolean | table
  ---@param err string | nil
  ---@return string? result
  ---@return string? error
  local function handle_result(result, err)
    -- Stop the cancellation timer if it exists
    if cancel_timer and not cancel_timer:is_closing() then
      cancel_timer:stop()
      cancel_timer:close()
    end

    -- Check for cancellation one more time before processing result
    if is_cancelled() then
      if on_log then on_log(tool_use.id, tool_use.name, "cancelled during result handling", "failed") end
      return nil, Helpers.CANCEL_TOKEN
    end

    if err ~= nil then
      if on_log then on_log(tool_use.id, tool_use.name, "Error: " .. vim.inspect(err), "failed") end
    else
      if on_log then on_log(tool_use.id, tool_use.name, "tool finished", "succeeded") end
    end
    ---@type string?
    local result_str
    if type(result) == "string" then
      result_str = result
    elseif result ~= nil then
      result_str = vim.json.encode(result)
    end
    return result_str, err
  end

  local ok, result, err = pcall(func, input_json, {
    session_ctx = opts.session_ctx or {},
    on_log = function(log)
      -- Check for cancellation during logging
      if is_cancelled() then return end
      if on_log then on_log(tool_use.id, tool_use.name, log, "running") end
    end,
    set_store = function(key, value)
      if opts.set_tool_use_store then opts.set_tool_use_store(tool_use.id, key, value) end
    end,
    on_complete = function(result, err)
      -- Check for cancellation before completing
      if completed then return end
      if is_cancelled() then
        complete(nil, Helpers.CANCEL_TOKEN)
        return
      end

      result, err = handle_result(result, err)
      if on_complete == nil then
        Utils.error("asynchronous tool " .. tool_use.name .. " result not handled")
        return
      end
      complete(result, err)
    end,
    streaming = opts.streaming,
    tool_use_id = opts.tool_use_id,
  })

  if completed then
    if not ok then error(result) end
    return
  end
  if not ok then
    completed = true
    return handle_result(nil, tostring(result))
  end

  -- Result and error being nil means that the tool was executed asynchronously
  if result == nil and err == nil and on_complete then return end
  return handle_result(result, err)
end

---@param tool_use AvanteLLMToolUse
---@return string
function M.stringify_tool_use(tool_use)
  local s = string.format("`%s`", tool_use.name)
  return s
end

return M
