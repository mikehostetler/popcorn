defmodule JidoActionWasm.BrowserTest do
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

    # Wait until the server is ready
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
      fn -> assert Playwright.Page.text_content(page, ~s|[id="state"]|) == "Ready." end,
      15_000
    )

    on_exit(fn ->
      Playwright.Page.close(page)
    end)

    [page: page]
  end

  test "runs the cheer visitor action", %{page: page} do
    sample_button = Playwright.Page.get_by_text(page, "Sample: Popcorn")
    Playwright.Locator.click(sample_button)
    Playwright.Page.click(page, ~s|button[id="run"]|)

    wait_for(fn ->
      result = Playwright.Page.text_content(page, ~s|[id="result"]|)
      assert result =~ ~s|"greeting": "Hello, Popcorn!!!!!"|
      assert result =~ ~s|"action": "cheer_visitor"|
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
