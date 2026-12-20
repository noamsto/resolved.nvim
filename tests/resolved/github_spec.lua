local github = require("resolved.github")

describe("GitHub batch fetching", function()
  local fetch = github.fetch

  after_each(function()
    github.fetch = fetch
  end)

  it("completes an empty batch immediately", function()
    local results
    github.fetch_batch({}, function(batch)
      results = batch
    end)
    assert.same({}, results)
  end)

  it("bounds outstanding requests and fetches each URL once, even on errors", function()
    local refs = {}
    for i = 1, 1000 do
      local ref = {
        owner = "a",
        repo = "b",
        number = i,
        type = "issue",
        url = "https://github.com/a/b/issues/" .. i,
      }
      table.insert(refs, ref)
      table.insert(refs, ref)
    end

    local pending = {}
    local started, peak, completed = 0, 0, 0
    github.fetch = function(_, _, number, _, callback)
      started = started + 1
      table.insert(pending, function()
        if number == 1 then
          callback("not found")
        else
          callback(nil, { title = tostring(number) })
        end
      end)
      peak = math.max(peak, #pending)
    end

    local results
    github.fetch_batch(refs, function(batch)
      completed = completed + 1
      results = batch
    end)
    while #pending > 0 do
      assert.equals(0, completed)
      table.remove(pending, 1)()
    end

    assert.equals(8, peak)
    assert.equals(1000, started)
    assert.equals(1, completed)
    assert.equals(1000, vim.tbl_count(results))
    assert.equals("not found", results[refs[1].url].err)
    assert.equals("1000", results[refs[#refs].url].state.title)
  end)

  it("reports each completed distinct fetch before the final callback", function()
    local refs = {}
    for i = 1, 5 do
      local ref = {
        owner = "a",
        repo = "b",
        number = i,
        type = "issue",
        url = "https://github.com/a/b/issues/" .. i,
      }
      table.insert(refs, ref)
      table.insert(refs, ref)
    end

    local pending = {}
    github.fetch = function(_, _, number, _, callback)
      table.insert(pending, function()
        callback(nil, { title = tostring(number) })
      end)
    end

    local progress, completed = {}, 0
    github.fetch_batch(refs, function()
      completed = completed + 1
    end, function(done, total)
      assert.equals(0, completed)
      table.insert(progress, { done, total })
    end)
    while #pending > 0 do
      table.remove(pending, 1)()
    end

    assert.same({ { 1, 5 }, { 2, 5 }, { 3, 5 }, { 4, 5 }, { 5, 5 } }, progress)
    assert.equals(1, completed)
  end)
end)

describe("GitHub auth", function()
  it("should check auth asynchronously", function()
    local completed = false
    local auth_ok = false
    local err_msg = nil

    github.check_auth_async(function(ok, err)
      completed = true
      auth_ok = ok
      err_msg = err
    end)

    -- Wait for async operation
    vim.wait(5000, function() return completed end)

    assert.is_true(completed)
    -- Don't assert auth_ok since it depends on environment
  end)

  it("should timeout if gh command hangs", function()
    -- This test would require mocking, skip for now
    pending("requires mocking gh command")
  end)
end)
