import "dotenv/config";
import { createInterface } from "node:readline/promises";
import { Writable } from "node:stream";
import { PrismaClient } from "@prisma/client";
import { bootstrapPlatformReviewer, enrollPlatformAccount } from "../src/modules/platform/platform.bootstrap";
import { validMfaKey } from "../src/modules/platform/platform.mfa";

async function main() {
  if (!process.stdin.isTTY || !process.stdout.isTTY || process.env.ALLOW_PLATFORM_BOOTSTRAP !== "true") {
    throw new Error("Use a private interactive terminal with ALLOW_PLATFORM_BOOTSTRAP=true");
  }
  const signingKey = process.env.PLATFORM_JWT_SECRET ?? "";
  const schoolKeys = [process.env.JWT_SECRET, process.env.JWT_REFRESH_SECRET];
  const encryptionKey = process.env.PLATFORM_MFA_ENCRYPTION_KEY ?? "";
  if (signingKey.length < 32 || schoolKeys.includes(signingKey) || !validMfaKey(encryptionKey) || [...schoolKeys, signingKey].includes(encryptionKey)) {
    throw new Error("Configure distinct platform signing and MFA encryption keys first");
  }
  let hidden = false;
  const output = new Writable({ write(chunk, _encoding, done) { if (!hidden) process.stdout.write(chunk); done(); } });
  const rl = createInterface({ input: process.stdin, output, terminal: true });
  const db = new PrismaClient({ log: [] });
  const ask = async (prompt: string, secret = false) => {
    process.stdout.write(prompt);
    hidden = secret;
    try { return await rl.question(""); }
    finally { hidden = false; if (secret) process.stdout.write("\n"); }
  };
  try {
    const mode = await ask("CREATE an initial Super Admin, or ENROLL an existing platform account: ");
    if (mode !== "CREATE" && mode !== "ENROLL") return;
    const fullName = mode === "CREATE" ? await ask("Full name: ") : "";
    const email = (await ask("Email: ")).trim().toLowerCase();
    const password = await ask(mode === "CREATE" ? "New password (12+ characters, hidden): " : "Current password (hidden): ", true);
    if (mode === "CREATE" && await ask("Confirm password: ", true) !== password) throw new Error("Passwords do not match");
    const seed = (await ask("New random 32-character Base32 key from your secure generator, already added to your authenticator (hidden): ", true)).trim().toUpperCase();
    if (!/^[A-Z2-7]{32}$/.test(seed)) throw new Error("Invalid authenticator key");
    const bits = [...seed].map(ch => "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567".indexOf(ch).toString(2).padStart(5, "0")).join("");
    const secret = Buffer.from(bits.match(/.{8}/g)!.map(byte => parseInt(byte, 2)));
    const code = await ask("Current six-digit authenticator code (hidden): ", true);
    if (mode === "CREATE") await bootstrapPlatformReviewer(db, { fullName, email, password, code }, secret, encryptionKey);
    else await enrollPlatformAccount(db, email, password, secret, code, encryptionKey);
    console.log("Enrollment complete. Use the next code at sign-in. Remove ALLOW_PLATFORM_BOOTSTRAP afterwards.");
  } finally { rl.close(); await db.$disconnect(); }
}

main().catch(() => {
  // Prisma errors may contain query parameters; never print credentials on failure.
  console.error("Bootstrap did not complete. Check configuration, migrations, unique email, password and reviewer limit. No overwrite is performed.");
  process.exitCode = 1;
});
