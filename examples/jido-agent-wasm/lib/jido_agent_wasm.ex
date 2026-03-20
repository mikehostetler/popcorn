defmodule JidoAgentWasm do
  use GenServer

  import Popcorn.Wasm, only: [is_wasm_message: 1]

  alias JidoAgentWasm.AgentHost
  alias JidoAgentWasm.Actions.RememberMessage
  alias JidoAgentWasm.Actions.SpawnHeartbeatWorker
  alias JidoAgentWasm.DemoAgent
  alias Popcorn.Wasm

  @agent_name "browser_agent"
  @process_name :main

  def start_link(_) do
    GenServer.start_link(__MODULE__, nil, name: @process_name)
  end

  @impl GenServer
  def init(_args) do
    Wasm.register(@process_name)
    IO.puts("Jido Agent WASM spike ready")
    {:ok, %{}}
  end

  @impl GenServer
  def handle_info(raw_msg, state) when is_wasm_message(raw_msg) do
    new_state = Wasm.handle_message!(raw_msg, &handle_wasm(&1, state))
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  defp handle_wasm({:wasm_call, %{"action" => action, "params" => params}}, state) do
    case run_browser_action(action, params) do
      {:ok, result} ->
        {:resolve, result, state}

      {:error, error} ->
        {:reject, inspect(error), state}
    end
  end

  defp handle_wasm({:wasm_call, payload}, state) do
    {:reject, %{"error" => "unknown action", "received" => payload}, state}
  end

  defp handle_wasm({:wasm_cast, _payload}, state), do: state

  defp run_browser_action("get_snapshot", _params), do: {:ok, snapshot()}
  defp run_browser_action("start_agent", _params), do: start_agent()
  defp run_browser_action("stop_agent", _params), do: stop_agent()

  defp run_browser_action("remember_message", params) do
    with_agent(fn pid ->
      message = params |> Map.get("message", "") |> to_string()

      case AgentHost.cmd(pid, RememberMessage, %{message: message}) do
        {:ok, host_state} -> {:ok, host_state}
        {:error, reason} -> {:error, reason}
      end
    end)
  end

  defp run_browser_action("spawn_worker", params) do
    with_agent(fn pid ->
      spawn_params = %{
        label: params |> Map.get("label", "browser-heartbeat") |> to_string(),
        interval_ms: normalize_interval(Map.get(params, "interval_ms", 250))
      }

      case AgentHost.cmd(pid, SpawnHeartbeatWorker, spawn_params) do
        {:ok, host_state} -> {:ok, host_state}
        {:error, reason} -> {:error, reason}
      end
    end)
  end

  defp run_browser_action("stop_first_worker", _params) do
    with_agent(fn pid ->
      case AgentHost.stop_first_worker(pid) do
        {:ok, host_state} -> {:ok, host_state}
        {:error, reason} -> {:error, reason}
      end
    end)
  end

  defp run_browser_action(action, _params),
    do: {:error, %{error: "unknown action", action: action}}

  defp start_agent do
    case lookup_agent_host() do
      {:ok, _pid} ->
        {:ok, snapshot()}

      {:error, :not_found} ->
        agent = DemoAgent.new(@agent_name)

        case AgentHost.start_link(agent: agent, name: @agent_name) do
          {:ok, _pid} -> {:ok, snapshot()}
          {:error, {:already_started, _pid}} -> {:ok, snapshot()}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp stop_agent do
    case lookup_agent_host() do
      {:ok, pid} ->
        GenServer.stop(pid, :normal)
        {:ok, stopped_snapshot()}

      {:error, :not_found} ->
        {:ok, stopped_snapshot()}
    end
  end

  defp with_agent(fun) do
    case lookup_agent_host() do
      {:ok, pid} -> fun.(pid)
      {:error, :not_found} -> {:error, %{error: "agent not started"}}
    end
  end

  defp snapshot do
    case lookup_agent_host() do
      {:ok, pid} ->
        case AgentHost.snapshot(pid) do
          {:ok, host_state} -> host_state
          host_state when is_map(host_state) -> host_state
          {:error, reason} -> %{"started" => false, "error" => inspect(reason)}
        end

      {:error, :not_found} ->
        stopped_snapshot()
    end
  end

  defp lookup_agent_host do
    case Registry.lookup(Jido.AgentRegistry, @agent_name) do
      [{pid, _value}] when is_pid(pid) ->
        if Process.alive?(pid) do
          {:ok, pid}
        else
          {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  end

  defp stopped_snapshot do
    %{
      "started" => false,
      "agent_name" => @agent_name,
      "status" => "stopped",
      "worker_count" => 0,
      "workers" => []
    }
  end

  defp normalize_interval(value) when is_integer(value), do: clamp_interval(value)

  defp normalize_interval(value) when is_binary(value) do
    case Integer.parse(value) do
      {integer, _rest} -> clamp_interval(integer)
      :error -> 250
    end
  end

  defp normalize_interval(_value), do: 250

  defp clamp_interval(value) when value < 100, do: 100
  defp clamp_interval(value) when value > 5_000, do: 5_000
  defp clamp_interval(value), do: value
end
