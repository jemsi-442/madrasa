import { env } from "../../config/env";
import { QuranContentClient } from "./quran-content";

// The credential and chapter list belong to the provider, not a school user.
// Each role's route must still authorize the caller before invoking this client.
export const quranContent = new QuranContentClient({
  enabled: env.QF_ENABLED, environment: env.QF_ENV,
  clientId: env.QF_CLIENT_ID, clientSecret: env.QF_CLIENT_SECRET,
});
