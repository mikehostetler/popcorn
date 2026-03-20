defmodule JidoAgentWasm.HeartbeatWorker do
  @moduledoc false

  use GenServer

  def start_link(opts) do
    GenServer.start_link(__MODULE__, Map.new(opts))
  end

  def snapshot(pid) do
    GenServer.call(pid, :snapshot)
  catch
    :exit, _reason ->
      %{
        pid: inspect(pid),
        alive: false
      }
  end

  @impl GenServer
  def init(opts) do
    state = %{
      label: Map.get(opts, :label, "browser-heartbeat"),
      interval_ms: normalize_interval(Map.get(opts, :interval_ms, 250)),
      tick_count: 0
    }

    schedule_tick(state.interval_ms)
    {:ok, state}
  end

  @impl GenServer
  def handle_call(:snapshot, _from, state) do
    {:reply,
     %{
       pid: inspect(self()),
       alive: true,
       label: state.label,
       interval_ms: state.interval_ms,
       tick_count: state.tick_count
     }, state}
  end

  @impl GenServer
  def handle_info(:tick, state) do
    schedule_tick(state.interval_ms)
    {:noreply, %{state | tick_count: state.tick_count + 1}}
  end

  defp schedule_tick(interval_ms) do
    Process.send_after(self(), :tick, interval_ms)
  end

  defp normalize_interval(value) when is_integer(value) and value < 100, do: 100
  defp normalize_interval(value) when is_integer(value) and value > 5_000, do: 5_000
  defp normalize_interval(value) when is_integer(value), do: value
  defp normalize_interval(_value), do: 250
end
