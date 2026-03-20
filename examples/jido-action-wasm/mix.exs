defmodule JidoActionWasm.MixProject do
  use Mix.Project

  def project do
    [
      app: :jido_action_wasm,
      version: "0.1.0",
      elixir: "~> 1.17",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: [
        build: ["deps.get", &npm_install/1, "popcorn.cook", &build_js/1],
        dev: ["build", "popcorn.server"]
      ]
    ]
  end

  def application do
    [
      extra_applications: [],
      mod: {JidoActionWasm.Application, []}
    ]
  end

  defp deps do
    [
      {:jido, "~> 1.0.0", runtime: false},
      {:popcorn, path: "../../popcorn/elixir"},
      {:playwright,
       github: "membraneframework-labs/playwright-elixir", runtime: false, only: :test}
    ]
  end

  defp npm_install(_) do
    {_, 0} =
      System.cmd("npm", ["install"],
        cd: Path.join(File.cwd!(), "assets"),
        into: IO.stream(:stdio, :line),
        stderr_to_stdout: true
      )
  end

  defp build_js(_) do
    {_, 0} =
      System.cmd("npm", ["run", "build"],
        cd: Path.join(File.cwd!(), "assets"),
        into: IO.stream(:stdio, :line),
        stderr_to_stdout: true
      )
  end
end
