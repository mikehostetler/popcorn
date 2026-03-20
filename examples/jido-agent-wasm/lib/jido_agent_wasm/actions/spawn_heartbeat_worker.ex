defmodule JidoAgentWasm.Actions.SpawnHeartbeatWorker do
  @moduledoc false

  use Jido.Action,
    name: "spawn_heartbeat_worker",
    description: "Requests a supervised heartbeat worker under the agent server",
    schema: [
      label: [type: :string, default: "browser-heartbeat"],
      interval_ms: [type: :integer, default: 250]
    ]

  alias Jido.Agent.Syscall.SpawnSyscall
  alias JidoAgentWasm.HeartbeatWorker

  @impl true
  def run(%{label: label, interval_ms: interval_ms}, _context) do
    clean_label =
      label
      |> String.trim()
      |> default_label()

    normalized_interval = normalize_interval(interval_ms)

    {:ok,
     %SpawnSyscall{
       module: HeartbeatWorker,
       args: [label: clean_label, interval_ms: normalized_interval]
     }}
  end

  defp default_label(""), do: "browser-heartbeat"
  defp default_label(label), do: label

  defp normalize_interval(interval) when interval < 100, do: 100
  defp normalize_interval(interval) when interval > 5_000, do: 5_000
  defp normalize_interval(interval), do: interval
end
