// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT

import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { afterAll, beforeAll, describe, expect, it, vi } from "vitest";

const state = vi.hoisted(() => ({ assets: process.env.BAR_TEST_RAPID_ASSET_ROOT, cache: "" }));
vi.mock("@main/config/app", () => ({
    get SCENARIO_IMAGE_PATH() { return state.cache; },
    getPackageReadPaths: () => [path.join(state.assets!, "packages")],
    getPoolReadPaths: () => [path.join(state.assets!, "pool")],
    getGamePaths: () => [],
}));
import { getScenarios } from "@main/content/game/game-scenarios";

describe.skipIf(!state.assets)("pinned Rapid scenario list", () => {
    beforeAll(async () => { state.cache = await fs.mkdtemp(path.join(os.tmpdir(), "bar-rapid-preview-")); });
    afterAll(async () => { await fs.rm(state.cache, { recursive: true, force: true }); });
    it("keeps all 24 playable missions and other previews after one real cache write fails", async () => {
        const id = "c01da4fc5d8da54d49fed89168cac647";
        const good = await getScenarios(id);
        expect(good).toHaveLength(24);
        const blocked = path.join(state.cache, "scenario001.jpg");
        const originallyAffected = good.filter(row => row.imagepath === blocked);
        expect(originallyAffected).toHaveLength(1);
        await fs.unlink(blocked);
        await fs.mkdir(blocked); // writeFile will fail with EISDIR even for root
        const result = await getScenarios(id);
        expect(result).toEqual(good.map(row => row.imagepath === blocked ? { ...row, imagepath: "" } : row));
        expect(result.length).toBe(24);
        for (const row of result) {
            expect(row.startscript.trim()).toMatch(/^\[Game\]\s*\{/i);
        }
        console.log("Normal=" + good.length + "; one failed preview write=" + result.length + "; unaffected records=" + (good.length - originallyAffected.length));
    }, 60000);
});
