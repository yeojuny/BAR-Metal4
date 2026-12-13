// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import fs from "node:fs";
import path from "node:path";
import { describe, expect, it } from "vitest";

const root = path.resolve(__dirname, "../../..");
const read = (name: string) => fs.readFileSync(path.join(root, name), "utf8");

describe("Electron package toolchain", () => {
    it("keeps the exact build Node pin consistent", () => {
        const node = read(".nvmrc").trim();
        const pkg = JSON.parse(read("package.json"));
        const lock = JSON.parse(read("package-lock.json"));
        expect(node).toMatch(/^\d+\.\d+\.\d+$/);
        expect(pkg.engines.node).toBe(node);
        expect(lock.packages[""].engines.node).toBe(node);
        expect(read(".mise.toml")).toContain(`node = "${node.split(".").slice(0, 2).join(".")}"`);
        expect(read("README.md")).toContain(`[Node.js ${node}]`);
    });

    it("pins the Electron runtime and keeps the preload a single CommonJS sandbox entry", () => {
        const pkg = JSON.parse(read("package.json"));
        const lock = JSON.parse(read("package-lock.json"));
        expect(pkg.devDependencies.electron).toBe(lock.packages["node_modules/electron"].version);
        expect(pkg.main).toBe(".vite/build/main.cjs");
        expect(read("src/main/main-window.ts")).toContain('path.join(__dirname, "../build/preload.cjs")');
        expect(read("vite.preload.config.mts")).toContain("inlineDynamicImports: true");
    });
});
