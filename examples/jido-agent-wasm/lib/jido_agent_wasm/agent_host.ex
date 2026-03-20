defmodule JidoAgentWasm.AgentHost do
  @moduledoc false

  use GenServer

  alias Jido.Agent.Syscall.{KillSyscall, SpawnSyscall}
  alias JidoAgentWasm.BrowserRunner
  alias JidoAgentWasm.HeartbeatWorker

  def start_link(opts) do
    agent = Keyword.fetch!(opts, :agent)
    name = Keyword.get(opts, :name, agent.id)

    GenServer.start_link(__MODULE__, agent, name: via_tuple(name))
  end

  def cmd(server, action, params \\ %{}) do
    GenServer.call(server, {:cmd, action, params})
  end

  def snapshot(server) do
    GenServer.call(server, :snapshot)
  end

  def stop_first_worker(server) do
    GenServer.call(server, :stop_first_worker)
  end

  @impl GenServer
  def init(agent) do
    {:ok, child_supervisor} = DynamicSupervisor.start_link(strategy: :one_for_one)
    {:ok, %{agent: agent, child_supervisor: child_supervisor, status: :idle}}
  end

  @impl GenServer
  def handle_call(:snapshot, _from, state) do
    {:reply, snapshot_from_state(state), state}
  end

  def handle_call(:stop_first_worker, _from, state) do
    case list_children(state) do
      [{_id, child_pid, _type, _modules} | _rest] ->
        :ok = DynamicSupervisor.terminate_child(state.child_supervisor, child_pid)
        {:reply, {:ok, snapshot_from_state(state)}, state}

      [] ->
        {:reply, {:ok, snapshot_from_state(state)}, state}
    end
  end

  def handle_call({:cmd, action, params}, _from, state) do
    running_state = %{state | status: :running}

    case state.agent.__struct__.cmd(state.agent, {action, params}, %{}, runner: BrowserRunner) do
      {:ok, agent} ->
        updated_state = %{running_state | agent: agent}

        case handle_syscalls(updated_state, Map.get(agent.result, :syscalls, [])) do
          {:ok, next_state} ->
            idle_state = %{next_state | status: :idle}
            {:reply, {:ok, snapshot_from_state(idle_state)}, idle_state}

          {:error, reason} ->
            {:reply, {:error, reason}, %{updated_state | status: :idle}}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, %{running_state | status: :idle}}
    end
  end

  defp handle_syscalls(state, syscalls) when is_list(syscalls) do
    Enum.reduce_while(syscalls, {:ok, state}, fn syscall, {:ok, acc_state} ->
      case execute_syscall(acc_state, syscall) do
        {:ok, new_state} -> {:cont, {:ok, new_state}}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp execute_syscall(state, %SpawnSyscall{module: module, args: args}) do
    case DynamicSupervisor.start_child(state.child_supervisor, {module, args}) do
      {:ok, _pid} -> {:ok, state}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_syscall(state, %KillSyscall{pid: pid}) do
    case DynamicSupervisor.terminate_child(state.child_supervisor, pid) do
      :ok -> {:ok, state}
      {:error, reason} -> {:error, reason}
    end
  end

  defp execute_syscall(_state, syscall), do: {:error, {:unsupported_syscall, syscall}}

  defp snapshot_from_state(state) do
    agent_module = state.agent.__struct__

    workers =
      state
      |> list_children()
      |> Enum.map(fn {_id, child_pid, _type, _modules} ->
        HeartbeatWorker.snapshot(child_pid)
      end)

    %{
      "started" => true,
      "agent_name" => agent_name(agent_module, state.agent),
      "agent_id" => state.agent.id,
      "server_pid" => inspect(self()),
      "status" => to_string(state.status),
      "worker_count" => length(workers),
      "workers" => stringify_keys(workers),
      "agent_state" => stringify_keys(state.agent.state),
      "result_status" => format_result_status(state.agent.result)
    }
  end

  defp list_children(state) do
    DynamicSupervisor.which_children(state.child_supervisor)
  end

  defp format_result_status(nil), do: "none"
  defp format_result_status(result), do: result |> Map.get(:status, "unknown") |> to_string()

  defp agent_name(agent_module, agent) do
    if function_exported?(agent_module, :name, 0) do
      agent_module.name()
    else
      agent.id
    end
  end

  defp stringify_keys(value) when is_map(value) do
    for {key, nested_value} <- value, into: %{} do
      {to_string(key), stringify_keys(nested_value)}
    end
  end

  defp stringify_keys(value) when is_list(value) do
    Enum.map(value, &stringify_keys/1)
  end

  defp stringify_keys(value)
       when is_atom(value) and not is_boolean(value) and not is_nil(value) do
    Atom.to_string(value)
  end

  defp stringify_keys(value), do: value

  defp via_tuple(name), do: {:via, Registry, {Jido.AgentRegistry, name}}
end
