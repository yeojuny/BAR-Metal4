import { defineConfig } from "vite";
import path from "path";

// https://vitejs.dev/config
export default defineConfig({
    resolve: {
        alias: {
            "@main": path.join(__dirname, "src/main"),
            "@renderer": path.join(__dirname, "src/renderer"),
            "@preload": path.join(__dirname, "src/preload"),
            $: path.join(__dirname, "vendor"),
        },
    },
    build: {
        sourcemap: true,
        rollupOptions: {
            // Forge 8's newer codeSplitting option is ignored by Vite 7's Rollup.
            // A sandboxed preload must remain self-contained on this fork's pinned Vite.
            output: { inlineDynamicImports: true },
        },
    },
});
