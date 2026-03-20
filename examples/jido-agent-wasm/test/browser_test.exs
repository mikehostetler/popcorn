defmodule JidoAgentWasm.BrowserTest do
  use ExUnit.Case

  setup_all do
    {:ok, _apps} = Application.ensure_all_started(:playwright)
    {_pid, browser} = Playwright.BrowserType.launch(:chromium)

    on_exit(fn ->
      Playwright.Browser.close(browser)
    end)

    port = 9876
    url = "http://localhost:#{port}"

    Task.start_link(fn -> Mix.Tasks.Popcorn.Server.run(["--port", to_string(port)]) end)

    page = Playwright.Browser.new_page(browser)
    wait_for(fn -> assert %{status: 200} = Playwright.Page.goto(page, url) end, 60_000)
    Playwright.Page.close(page)

    [browser: browser, url: url]
  end

  setup %{browser: browser, url: url} do
    page = Playwright.Browser.new_page(browser)
    response = Playwright.Page.goto(page, url)
    assert response.status == 200

    wait_for(
      fn -> assert Playwright.Page.text_content(page, ~s|[id="state"]|) == "Agent stopped." end,
      15_000
    )

    on_exit(fn ->
      Playwright.Page.close(page)
    end)

    [page: page]
  end

  test "runs the agent lifecycle in the browser", %{page: page} do
    Playwright.Page.click(page, ~s|button[id="start-agent"]|)

    wait_for(fn ->
      result = Playwright.Page.text_content(page, ~s|[id="result"]|)
      assert result =~ ~s|"started": true|
      assert result =~ ~s|"status": "idle"|
    end)

    Playwright.Page.fill(page, ~s|input[id="message"]|, "browser memory")
    Playwright.Page.click(page, ~s|button[id="remember-message"]|)

    wait_for(fn ->
      result = Playwright.Page.text_content(page, ~s|[id="result"]|)
      assert result =~ ~s|"last_message": "browser memory"|
      assert result =~ ~s|"last_action": "remember_message"|
    end)

    Playwright.Page.fill(page, ~s|input[id="worker-label"]|, "worker-one")
    Playwright.Page.fill(page, ~s|input[id="worker-interval"]|, "200")
    Playwright.Page.click(page, ~s|button[id="spawn-worker"]|)

    wait_for(fn ->
      result = Playwright.Page.text_content(page, ~s|[id="result"]|)
      assert result =~ ~s|"worker_count": 1|
      assert result =~ ~s|"label": "worker-one"|
    end)

    Playwright.Page.click(page, ~s|button[id="stop-worker"]|)

    wait_for(fn ->
      result = Playwright.Page.text_content(page, ~s|[id="result"]|)
      assert result =~ ~s|"worker_count": 0|
    end)

    Playwright.Page.click(page, ~s|button[id="stop-agent"]|)

    wait_for(fn ->
      result = Playwright.Page.text_content(page, ~s|[id="result"]|)
      assert result =~ ~s|"started": false|
    end)
  end

  defp wait_for(fun, timeout \\ 5_000)

  defp wait_for(fun, timeout) when timeout <= 0 do
    fun.()
  end

  defp wait_for(fun, timeout) do
    try do
      fun.()
    rescue
      ExUnit.AssertionError ->
        dt = 100
        Process.sleep(dt)
        wait_for(fun, timeout - dt)
    end
  end
end
