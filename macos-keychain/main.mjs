// macos-keychain's main step: import.sh imports the .p12 into a keychain of
// its own. The inputs reach the script under its own names alone.
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const env = Object.fromEntries(
  Object.entries(process.env).filter(([name]) => !name.startsWith("INPUT_")),
);
env.P12 = process.env.INPUT_P12 ?? "";
env.P12_PASSWORD = process.env.INPUT_PASSWORD ?? "";
env.KIND = process.env.INPUT_IDENTITY || "Developer ID Application";

const script = fileURLToPath(new URL("import.sh", import.meta.url));
const result = spawnSync("bash", [script], { env, stdio: "inherit" });
if (result.error) {
  console.log(`::error::import.sh didn't run: ${result.error.message}`);
}
process.exitCode = result.status ?? 1;
