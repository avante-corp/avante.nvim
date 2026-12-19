local Elicitation = require("avante.ui.acp_elicitation")
local Utils = require("avante.utils")
local stub = require("luassert.stub")

describe("ACP form elicitation", function()
  local select_stub, input_stub, warn_stub
  local selects, inputs, prompts

  ---Scripted answers: a select answer is the label to pick (nil dismisses), an input answer is the text.
  local function script(select_answers, input_answers)
    selects, inputs, prompts = select_answers or {}, input_answers or {}, {}
    select_stub = stub(vim.ui, "select").invokes(function(items, opts, on_choice)
      table.insert(prompts, opts.prompt)
      local wanted = table.remove(selects, 1)
      for _, item in ipairs(items) do
        local label = opts.format_item and opts.format_item(item) or item
        if label == wanted then return on_choice(item) end
      end
      on_choice(nil)
    end)
    input_stub = stub(vim.ui, "input").invokes(function(opts, on_confirm)
      table.insert(prompts, opts.prompt)
      on_confirm(table.remove(inputs, 1))
    end)
  end

  before_each(function() warn_stub = stub(Utils, "warn") end)

  after_each(function()
    warn_stub:revert()
    if select_stub then select_stub:revert() end
    if input_stub then input_stub:revert() end
  end)

  local function ask(schema)
    local response
    Elicitation.ask(
      { sessionId = "s1", mode = "form", message = "Pick a plan", requestedSchema = schema },
      function(r) response = r end
    )
    return response
  end

  local plan_schema = {
    type = "object",
    properties = {
      plan = {
        type = "string",
        title = "Plan",
        oneOf = { { const = "quick", title = "Quick" }, { const = "full", title = "Full" } },
      },
      tests = { type = "boolean", title = "Run tests" },
      retries = { type = "integer", minimum = 0, maximum = 5 },
      note = { type = "string" },
    },
    required = { "plan", "retries" },
  }

  it("collects every field type and accepts", function()
    script({ "Answer", "Full", "Yes" }, { "be quick", "2" })

    local response = ask(plan_schema)

    assert.same({
      action = "accept",
      content = { plan = "full", tests = true, retries = 2, note = "be quick" },
    }, response)
    assert.same({ "Pick a plan", "note: ", "Plan", "retries: ", "Run tests" }, prompts)
  end)

  it("leaves optional fields out when skipped", function()
    script({ "Answer", "Quick", "(skip)" }, { "", "0" })

    assert.same({ action = "accept", content = { plan = "quick", retries = 0 } }, ask(plan_schema))
  end)

  it("asks again when a number is out of range or not whole", function()
    script({ "Answer", "Quick", "No" }, { "", "9", "1.5", "3" })

    assert.same({ action = "accept", content = { plan = "quick", tests = false, retries = 3 } }, ask(plan_schema))
    assert.stub(warn_stub).was_called(2)
  end)

  it("declines and cancels", function()
    script({ "Decline" })
    assert.same({ action = "decline" }, ask(plan_schema))
    select_stub:revert()
    input_stub:revert()

    script({ "Answer" }, { nil })
    assert.same({ action = "cancel" }, ask(plan_schema))
  end)

  it("picks several values for a multi-select field", function()
    script({ "Answer", "Lint", "Test", "(done)" })

    local response = ask({
      type = "object",
      properties = {
        checks = {
          type = "array",
          items = {
            anyOf = {
              { const = "lint", title = "Lint" },
              { const = "test", title = "Test" },
              { const = "e2e", title = "E2E" },
            },
          },
        },
      },
    })

    assert.same({ action = "accept", content = { checks = { "lint", "test" } } }, response)
  end)

  it("declines a form with a field it cannot show", function()
    script({})

    assert.same({ action = "decline" }, ask({ type = "object", properties = { location = { type = "object" } } }))
    assert.stub(select_stub).was_not_called()
    assert.stub(warn_stub).was_called(1)
  end)
end)
