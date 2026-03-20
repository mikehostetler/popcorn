# Jido Action in WASM

A tiny browser-based spike that runs a custom `Jido.Action` through Popcorn and WebAssembly.

This example intentionally pins `{:jido, "~> 1.0.0"}` because the Popcorn repo currently targets Elixir `1.17.3` / OTP `26.0.2`, while newer Jido releases require newer Elixir versions.

## Usage

From the repository root:

```bash
pnpm install
mise run dev --example jido-action-wasm
```

or directly from the example directory:

```bash
mise exec -- mix dev
```

and visit [localhost:4000](http://localhost:4000)

The page can be served by any other HTTP server as well, but it must add the following response headers:

```
Cross-Origin-Opener-Policy: "same-origin"
Cross-Origin-Embedder-Policy: "require-corp"
```

for the WASM runtime to work.
