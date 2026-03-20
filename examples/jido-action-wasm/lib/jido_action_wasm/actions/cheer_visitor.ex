defmodule JidoActionWasm.Actions.CheerVisitor do
  use Jido.Action,
    name: "cheer_visitor",
    description: "Formats a friendly greeting for the browser demo",
    schema: [
      name: [type: :string, required: true],
      excitement: [type: :integer, default: 1]
    ]

  @impl true
  def run(%{name: visitor_name, excitement: excitement}, context) do
    clean_name =
      visitor_name
      |> String.trim()
      |> default_name()

    clamped_excitement = clamp_excitement(excitement)
    punctuation = String.duplicate("!", clamped_excitement)
    source = Map.get(context, :source) || Map.get(context, "source")

    {:ok,
     %{
       action_name: name(),
       clean_name: clean_name,
       excitement: clamped_excitement,
       greeting: "Hello, #{clean_name}#{punctuation}",
       context_source: source
     }}
  end

  defp default_name(""), do: "friend"
  defp default_name(value), do: value

  defp clamp_excitement(value) when value < 1, do: 1
  defp clamp_excitement(value) when value > 6, do: 6
  defp clamp_excitement(value), do: value
end
