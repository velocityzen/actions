// macos-keychain's post step, when the job ends, passed or failed: deletes
// the keychain the main step made and takes it out of the search list. An
// earlier step may have deleted it already.
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";

const keychain = process.env.STATE_keychain;
if (!keychain) {
  console.log("No keychain was made.");
} else if (!existsSync(keychain)) {
  console.log(`${keychain} is gone already.`);
} else {
  const result = spawnSync("security", ["delete-keychain", keychain], {
    stdio: "inherit",
  });
  if (result.status === 0) {
    console.log(`Deleted ${keychain}.`);
  } else {
    console.log(`::warning::security delete-keychain ${keychain} failed.`);
  }
}
