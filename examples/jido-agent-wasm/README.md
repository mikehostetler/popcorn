# Jido.Agent x WASM

This example spikes a minimal `Jido.Agent` lifecycle fully in the browser with Popcorn and AtomVM.

## What it demonstrates

- a custom `Jido.Agent` running inside wasm
- a small `AgentHost` GenServer that keeps the agent alive as a browser process
- a browser-safe runner that executes Jido actions without the telemetry and timeout paths that crash in wasm
- a stateful agent command that updates agent state
- an agent command that spawns a supervised child worker process
- browser controls for start, inspect, spawn, stop worker, and stop agent
- a Playwright browser test covering the lifecycle end to end

## Why not `Jido.Agent.Server`

The first attempt used `Jido.Agent.Server`, but it pulled in signal and pubsub behavior that depends on runtime features AtomVM does not currently provide in this environment. The working spike keeps the important part for this experiment, a long-lived Jido agent process with child process lifecycle, while replacing the server wrapper with a lightweight wasm-safe host.

## Why Jido `1.0.0`

Popcorn currently pins Elixir `1.17.3` / OTP `26.0.2`, so this spike targets `jido` `~> 1.0.0`, which is compatible with that toolchain.

## Run it

```bash
cd examples/jido-agent-wasm
mise exec -- mix build
mise exec -- mix popcorn.server --port 9876
```

Then open `http://localhost:9876`.

## Test it

```bash
cd examples/jido-agent-wasm
mise exec -- env MIX_ENV=test mix test test/browser_test.exs
```

## Main files

- `lib/jido_agent_wasm.ex` - wasm bridge and runtime entrypoint
- `lib/jido_agent_wasm/agent_host.ex` - long-lived host process around the agent struct
- `lib/jido_agent_wasm/browser_runner.ex` - wasm-safe runner for Jido workflow execution
- `lib/jido_agent_wasm/demo_agent.ex` - minimal browser-safe `Jido.Agent`
- `lib/jido_agent_wasm/heartbeat_worker.ex` - supervised child worker
- `assets/index.js` - browser runtime integration
- `test/browser_test.exs` - end-to-end browser coverage
