import { defineConfig } from "tsup";

export default defineConfig({
  entry: ["src/index.ts"],
  format: ["cjs", "esm"],
  dts: true,
  sourcemap: true,
  clean: true,
  treeshake: true,
  // Voice transport is a regular dependency — not externalized
  // tsup keeps the import so the consumer's bundler resolves it from node_modules
  outDir: "dist",
});
