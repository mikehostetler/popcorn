defmodule JidoAgentWasm.Actions.RememberMessage do
  @moduledoc false

  use Jido.Action,
    name: "remember_message",
    description: "Stores a short message in the agent state",
    schema: [
      message: [type: :string, required: true]
    ]

  @impl true
  def run(%{message: message}, _context) do
    clean_message =
      message
      |> String.trim()
      |> default_message()

    {:ok,
     %{
       last_message: clean_message,
       message_length: String.length(clean_message)
     }}
  end

  defp default_message(""), do: "empty message"
  defp default_message(message), do: message
end
