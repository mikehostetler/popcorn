defmodule JidoActionWasm do
  use GenServer
  import Popcorn.Wasm, only: [is_wasm_message: 1]
  alias Jido.Workflow
  alias JidoActionWasm.Actions.CheerVisitor
  alias Popcorn.Wasm

  @process_name :main

  def start_link(_) do
    GenServer.start_link(__MODULE__, nil, name: @process_name)
  end

  @impl GenServer
  def init(_args) do
    Wasm.register(@process_name)
    IO.puts("Jido Action WASM spike ready")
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

  defp handle_wasm({:wasm_call, %{"action" => "run_greet_action", "params" => params}}, state) do
    case run_cheer_visitor(params) do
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

  defp run_cheer_visitor(params) do
    workflow_params = %{
      name: params |> Map.get("name", "") |> to_string(),
      excitement: normalize_excitement(Map.get(params, "excitement", 1))
    }

    with {:ok, result} <-
           Workflow.run(
             CheerVisitor,
             workflow_params,
             %{source: "browser"},
             telemetry: :silent,
             max_retries: 0
           ) do
      {:ok,
       %{
         "action" => CheerVisitor.name(),
         "description" => CheerVisitor.description(),
         "result" => stringify_keys(result)
       }}
    end
  end

  defp normalize_excitement(value) when is_integer(value), do: clamp_excitement(value)

  defp normalize_excitement(value) when is_binary(value) do
    case Integer.parse(value) do
      {integer, _rest} -> clamp_excitement(integer)
      :error -> 1
    end
  end

  defp normalize_excitement(_value), do: 1

  defp clamp_excitement(value) when value < 1, do: 1
  defp clamp_excitement(value) when value > 6, do: 6
  defp clamp_excitement(value), do: value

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
end
