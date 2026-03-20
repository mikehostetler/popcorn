import { Popcorn } from "@swmansion/popcorn";

const RUN_GREET_ACTION = "run_greet_action";
const TIMEOUT_MS = 10_000;

const Elements = {
  get runButton() {
    return document.getElementById("run");
  },
  get clearButton() {
    return document.getElementById("clear");
  },
  get nameInput() {
    return document.getElementById("name");
  },
  get excitementInput() {
    return document.getElementById("excitement");
  },
  get excitementValue() {
    return document.getElementById("excitement-value");
  },
  get exampleButtons() {
    return document.querySelectorAll('button[data-type="example"]');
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
  const popcorn = await Popcorn.init({
    debug: true,
    bundlePath: "/wasm/bundle.avm",
    onStdout: (text) => displayLog(text, { isError: false }),
    onStderr: (text) => displayLog(text, { isError: true }),
  });

  Elements.stateDisplay.textContent = "Ready.";
  syncExcitementValue();

  Elements.exampleButtons.forEach((button) => {
    button.onclick = () => {
      Elements.nameInput.value = button.dataset.name ?? "Jido";
      Elements.excitementInput.value = button.dataset.excitement ?? "3";
      syncExcitementValue();
    };
  });

  Elements.clearButton.onclick = () => {
    Elements.logsDisplay.innerHTML = "";
  };

  Elements.excitementInput.addEventListener("input", syncExcitementValue);
  Elements.runButton.onclick = () => runAction(popcorn);
  Elements.nameInput.addEventListener("keydown", onEnter(() => runAction(popcorn)));
}

function onEnter(fn) {
  return (event) => {
    if (event.key === "Enter") {
      fn();
    }
  };
}

function syncExcitementValue() {
  Elements.excitementValue.textContent = Elements.excitementInput.value;
}

async function runAction(/** @type {Popcorn} */ popcorn) {
  const name = Elements.nameInput.value.trim();
  const excitement = Number(Elements.excitementInput.value);

  if (name === "") {
    Elements.stateDisplay.textContent = "Name required.";
    Elements.timeDisplay.textContent = "";
    Elements.resultDisplay.textContent = "Please provide a visitor name.";
    return;
  }

  Elements.stateDisplay.textContent = "Running Jido.Action...";
  Elements.logsDisplay.innerHTML = "";
  Elements.resultDisplay.textContent = "";
  Elements.timeDisplay.textContent = "";

  try {
    const { data, durationMs, error } = await popcorn.call(
      {
        action: RUN_GREET_ACTION,
        params: { name, excitement },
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

    Elements.stateDisplay.textContent = "Done.";
    Elements.timeDisplay.textContent = `${durationMs.toFixed(3)} ms`;
    Elements.resultDisplay.textContent = JSON.stringify(data, null, 2);
  } catch (error) {
    Elements.stateDisplay.textContent = "Runtime error.";
    Elements.resultDisplay.textContent = formatValue(error);
  }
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
  await setup();
} catch (error) {
  Elements.stateDisplay.textContent = "Startup error.";
  Elements.resultDisplay.textContent = formatValue(error);
  console.error(error);
}
