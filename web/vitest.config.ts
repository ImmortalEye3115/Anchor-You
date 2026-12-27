import path from "node:path";
import { defineConfig } from "vitest/config";

export default defineConfig({
  resolve: {
    alias: {
      "@": path.resolve(__dirname, "."),
    },
  },
  test: {
    include: ["**/*.test.{ts,tsx}"],
    environment: "node",
    // Its files import each other without extensions, which Node refuses.
    server: { deps: { inline: [/material-color-utilities/] } },
  },
});
