defmodule JidoAgentWasm.DemoAgent do
  @moduledoc false

  use Jido.Agent,
    name: "browser_agent",
    description: "A browser-safe Jido agent for wasm lifecycle testing",
    runner: JidoAgentWasm.BrowserRunner,
    actions: [
      JidoAgentWasm.Actions.RememberMessage,
      JidoAgentWasm.Actions.SpawnHeartbeatWorker
    ],
    schema: [
      last_message: [type: :string, default: "nothing yet"],
      last_action: [type: :string, default: "none"],
      last_worker_label: [type: :string, default: "none"],
      command_count: [type: :integer, default: 0],
      spawned_workers: [type: :integer, default: 0],
      command_history: [type: {:list, :string}, default: []]
    ]

  alias Jido.Agent.Syscall.SpawnSyscall

  @impl true
  def on_after_run(agent, result) do
    last_action =
      result.instructions
      |> List.last()
      |> case do
        nil -> "none"
        instruction -> instruction.action.name()
      end

    history_entry =
      case result.syscalls do
        [%SpawnSyscall{args: args} | _rest] ->
          label = args |> Keyword.get(:label, "worker") |> to_string()
          "spawned #{label}"

        _other ->
          last_action
      end

    new_state =
      agent.state
      |> Map.update!(:command_count, &(&1 + length(result.instructions)))
      |> Map.put(:last_action, last_action)
      |> Map.update!(:command_history, fn history ->
        [history_entry | history] |> Enum.take(8)
      end)
      |> maybe_track_spawn(result.syscalls)

    {:ok, %{agent | state: new_state}}
  end

  defp maybe_track_spawn(state, [%SpawnSyscall{args: args} | _rest]) do
    label = args |> Keyword.get(:label, "worker") |> to_string()

    state
    |> Map.update!(:spawned_workers, &(&1 + 1))
    |> Map.put(:last_worker_label, label)
  end

  defp maybe_track_spawn(state, _syscalls), do: state
end
