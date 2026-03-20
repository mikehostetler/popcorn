defmodule JidoAgentWasm.BrowserRunner do
  @moduledoc false

  @behaviour Jido.Runner

  alias Jido.Agent.{Directive, Syscall}
  alias Jido.Error
  alias Jido.Runner.{Instruction, Result}
  alias Jido.Workflow

  @impl true
  def run(%{pending_instructions: instructions} = agent, _opts \\ []) do
    case :queue.out(instructions) do
      {{:value, %Instruction{} = instruction}, remaining} ->
        execute_instruction(agent, instruction, remaining)

      {:empty, _} ->
        {:ok,
         %Result{
           initial_state: agent.state,
           instructions: [],
           result_state: agent.state,
           directives: [],
           syscalls: [],
           status: :ok
         }}
    end
  end

  defp execute_instruction(agent, instruction, remaining) do
    result = %Result{
      initial_state: agent.state,
      instructions: [instruction],
      pending_instructions: remaining
    }

    case Workflow.run(
           instruction.action,
           instruction.params,
           instruction.context,
           telemetry: :silent,
           timeout: 0,
           max_retries: 0
         ) do
      {:ok, result_value} ->
        handle_successful_execution(result, result_value)

      {:error, %Error{} = error} ->
        {:error, %{result | error: error, status: :error}}

      {:error, reason} ->
        {:error, %{result | error: Error.execution_error(inspect(reason)), status: :error}}
    end
  end

  defp handle_successful_execution(result, result_value) do
    cond do
      Directive.is_directive?(result_value) ->
        {:ok,
         %{
           result
           | result_state: %{},
             directives: [result_value],
             syscalls: [],
             status: :ok
         }}

      Syscall.is_syscall?(result_value) ->
        {:ok,
         %{
           result
           | result_state: %{},
             directives: [],
             syscalls: [result_value],
             status: :ok
         }}

      true ->
        {:ok, %{result | result_state: result_value, directives: [], syscalls: [], status: :ok}}
    end
  end
end
