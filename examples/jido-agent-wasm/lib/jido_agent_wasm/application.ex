defmodule JidoAgentWasm.Application do
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      {Task.Supervisor, name: Jido.Workflow.TaskSupervisor},
      {Registry, keys: :unique, name: Jido.AgentRegistry},
      JidoAgentWasm
    ]

    opts = [strategy: :one_for_one, name: JidoAgentWasm.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
