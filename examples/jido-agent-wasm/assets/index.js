import { Popcorn } from "@swmansion/popcorn";

const TIMEOUT_MS = 10_000;
const Actions = {
  startAgent: "start_agent",
  snapshot: "get_snapshot",
  rememberMessage: "remember_message",
  spawnWorker: "spawn_worker",
  stopWorker: "stop_first_worker",
  stopAgent: "stop_agent",
};

const Elements = {
  get startAgentButton() {
    return document.getElementById("start-agent");
  },
  get refreshAgentButton() {
    return document.getElementById("refresh-agent");
  },
  get stopAgentButton() {
    return document.getElementById("stop-agent");
  },
  get rememberMessageButton() {
    return document.getElementById("remember-message");
  },
  get spawnWorkerButton() {
    return document.getElementById("spawn-worker");
  },
  get stopWorkerButton() {
    return document.getElementById("stop-worker");
  },
  get clearButton() {
    return document.getElementById("clear");
  },
  get messageInput() {
    return document.getElementById("message");
  },
  get workerLabelInput() {
    return document.getElementById("worker-label");
  },
  get workerIntervalInput() {
    return document.getElementById("worker-interval");
  },
  get stateDisplay() {
    return document.getElementById("state");
  },
  get timeDisplay() {
    return document.getElementById("time");
  },
  get resultDisplay() {
    return document.getElementById("result");
  },
  get logsDisplay() {
    return document.getElementById("logs");
  },
};

async function setup() {
  Elements.clearButton.onclick = () => {
    Elements.logsDisplay.innerHTML = "";
  };

  Elements.stateDisplay.textContent = "Starting runtime...";
  Elements.resultDisplay.textContent = "Loading browser runtime...";
  setControlsDisabled(true);

  const popcorn = await Popcorn.init({
    debug: true,
    bundlePath: "/wasm/bundle.avm",
    onStdout: (text) => displayLog(text, { isError: false }),
    onStderr: (text) => displayLog(text, { isError: true }),
  });

  Elements.startAgentButton.onclick = () =>
    callRuntime(popcorn, Actions.startAgent, {}, "Starting agent...");
  Elements.refreshAgentButton.onclick = () =>
    callRuntime(popcorn, Actions.snapshot, {}, "Refreshing snapshot...");
  Elements.stopAgentButton.onclick = () =>
    callRuntime(popcorn, Actions.stopAgent, {}, "Stopping agent...");
  Elements.rememberMessageButton.onclick = () =>
    callRuntime(
      popcorn,
      Actions.rememberMessage,
      {
        message: Elements.messageInput.value,
      },
      "Running remember_message...",
    );
  Elements.spawnWorkerButton.onclick = () =>
    callRuntime(
      popcorn,
      Actions.spawnWorker,
      {
        label: Elements.workerLabelInput.value,
        interval_ms: Number(Elements.workerIntervalInput.value),
      },
      "Spawning worker...",
    );
  Elements.stopWorkerButton.onclick = () =>
    callRuntime(popcorn, Actions.stopWorker, {}, "Stopping worker...");

  await callRuntime(popcorn, Actions.snapshot, {}, "Loading snapshot...");
  setControlsDisabled(false);
}

async function callRuntime(/** @type {Popcorn} */ popcorn, action, params, pendingLabel) {
  Elements.stateDisplay.textContent = pendingLabel;
  Elements.timeDisplay.textContent = "";
  setControlsDisabled(true);

  try {
    const { data, durationMs, error } = await popcorn.call(
      {
        action,
        params,
      },
      {
        timeoutMs: TIMEOUT_MS,
      },
    );

    if (error !== undefined) {
      Elements.stateDisplay.textContent = "Action failed.";
      Elements.resultDisplay.textContent = formatValue(error);
      return;
    }

    Elements.stateDisplay.textContent = data.started ? "Agent running." : "Agent stopped.";
    Elements.timeDisplay.textContent = `${durationMs.toFixed(3)} ms`;
    Elements.resultDisplay.textContent = JSON.stringify(data, null, 2);
  } catch (error) {
    Elements.stateDisplay.textContent = "Runtime error.";
    Elements.resultDisplay.textContent = formatValue(error);
  } finally {
    setControlsDisabled(false);
  }
}

function setControlsDisabled(disabled) {
  for (const element of getInteractiveControls()) {
    element.disabled = disabled;
  }
}

function getInteractiveControls() {
  return [
    Elements.startAgentButton,
    Elements.refreshAgentButton,
    Elements.stopAgentButton,
    Elements.rememberMessageButton,
    Elements.spawnWorkerButton,
    Elements.stopWorkerButton,
    Elements.messageInput,
    Elements.workerLabelInput,
    Elements.workerIntervalInput,
  ];
}

function formatValue(value) {
  if (typeof value === "string") {
    return value;
  }

  try {
    return JSON.stringify(value, null, 2);
  } catch (_error) {
    return String(value);
  }
}

function displayLog(log, { isError }) {
  const lineElement = document.createElement("span");
  lineElement.textContent = log;

  if (isError) {
    lineElement.style.color = "var(--swm-red-100)";
  }

  Elements.logsDisplay.appendChild(lineElement);
  Elements.logsDisplay.scrollTo({
    top: Elements.logsDisplay.scrollHeight,
    behavior: "instant",
  });
}

try {
  setControlsDisabled(true);
  await setup();
} catch (error) {
  Elements.stateDisplay.textContent = "Startup error.";
  Elements.resultDisplay.textContent = formatValue(error);
  console.error(error);
}
