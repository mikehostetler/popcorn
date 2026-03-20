defmodule JidoActionWasm.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: Jido.Workflow.TaskSupervisor},
      {Registry, keys: :unique, name: Jido.AgentRegistry},
      {DynamicSupervisor, strategy: :one_for_one, name: Jido.AgentSupervisor},
      JidoActionWasm
    ]

    opts = [strategy: :one_for_one, name: JidoActionWasm.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
