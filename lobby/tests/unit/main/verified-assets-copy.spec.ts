// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT
import { afterEach, beforeEach, describe, expect, it } from "vitest";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { checkNewAssetsRoot, copyVerifiedAssets } from "../../../src/main/services/verified-assets-copy";

describe("verified assets transfer", () => {
    let root: string, state: string, src: string, dst: string;
    beforeEach(async () => {
        root = await fs.realpath(await fs.mkdtemp(path.join(os.tmpdir(), "bar-assets-spec-")));
        state = path.join(root, "state"); src = path.join(state, "assets"); dst = path.join(root, "target");
        await fs.mkdir(src, { recursive: true }); await fs.mkdir(dst);
        await fs.writeFile(path.join(src, "model"), "exact bytes");
    });
    afterEach(async () => { await fs.rm(root, { recursive: true, force: true }); });
    it("validates a separate folder and keeps both byte-identical copies and internal links", async () => {
        await fs.symlink("model", path.join(src, "ref"));
        expect(await checkNewAssetsRoot(src, dst, state, true)).toBe(dst);
        await copyVerifiedAssets(src, dst, () => {});
        for (const dir of [src, dst]) expect(await fs.readFile(path.join(dir, "ref"), "utf8")).toBe("exact bytes");
    });
    it("refuses identical, nested, ancestor, or physically aliased folders", async () => {
        const nested = path.join(src, "inside"); await fs.mkdir(nested);
        const alias = path.join(root, "alias"); await fs.symlink(nested, alias);
        for (const dest of [src, nested, alias, root, state]) await expect(checkNewAssetsRoot(src, dest, state, true)).rejects.toThrow();
    });
    it("cannot overwrite existing contents or follow links to outside the selected tree", async () => {
        await fs.writeFile(path.join(dst, "model"), "keep");
        await expect(copyVerifiedAssets(src, dst, () => {})).rejects.toThrow(/empty/);
        expect(await fs.readFile(path.join(dst, "model"), "utf8")).toBe("keep");
        await fs.unlink(path.join(dst, "model"));
        await fs.symlink("../other", path.join(src, "outside"));
        await expect(copyVerifiedAssets(src, dst, () => {})).rejects.toThrow(/outside/);
        expect(await fs.readdir(dst)).toEqual([]);
    });
});
