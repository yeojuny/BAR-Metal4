// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT

import fs from "node:fs";
import { createHash } from "node:crypto";
import path from "node:path";

const fsp = fs.promises;
const within = (p: string, base: string) => p === base || p.startsWith(base.endsWith(path.sep) ? base : base + path.sep);

export async function checkNewAssetsRoot(src: string, dest: string, state: string, transfer: boolean): Promise<string> {
    if (!path.isAbsolute(dest) || /[\r\n\0]/.test(dest)) throw new Error("Select an absolute assets folder.");
    let current: string;
    try { current = await fsp.realpath(src); }
    catch (error) {
        if (transfer || (error as NodeJS.ErrnoException).code !== "ENOENT") throw error;
        current = path.resolve(src); // Allow repointing an unavailable external drive.
    }
    const target = await fsp.realpath(dest);
    const stateRoot = await fsp.realpath(state);
    if (!(await fsp.stat(target)).isDirectory() || target === path.parse(target).root ||
        within(target, current) || within(current, target) || within(stateRoot, target) ||
        (within(target, stateRoot) && target !== path.join(stateRoot, "assets"))) {
        throw new Error("Choose a separate assets folder, not the current folder, the state folder, or an overlapping folder.");
    }
    return target;
}

async function digest(file: string): Promise<string> {
    const hash = createHash("sha256");
    for await (const chunk of fs.createReadStream(file)) hash.update(chunk as Buffer);
    return hash.digest("hex");
}

// Nothing from the source is ever removed. Publish the new root only after a
// second walk verifies the names, types, file bytes, and internal link targets.
export async function copyVerifiedAssets(src: string, target: string, progress: (copied: number, total: number) => void): Promise<void> {
    if ((await fsp.readdir(target)).length) throw new Error("For a transfer, select an empty destination folder. Existing files are never overwritten.");
    const walk = async (dir: string, visit: (p: string, kind: "file" | "link" | "dir") => Promise<void>, rel = "") => {
        for (const entry of await fsp.readdir(path.join(dir, rel), { withFileTypes: true })) {
            const p = path.join(rel, entry.name);
            if (entry.isDirectory()) { await visit(p, "dir"); await walk(dir, visit, p); }
            else if (entry.isFile()) await visit(p, "file");
            else if (entry.isSymbolicLink()) await visit(p, "link");
            else throw new Error("Unsupported asset entry: " + p);
        }
    };
    let copied = 0;
    const manifest = new Map<string, "file" | "link" | "dir">();
    await walk(src, async (p, kind) => {
        if (kind === "link") {
            const link = await fsp.readlink(path.join(src, p));
            if (path.isAbsolute(link) || !within(path.resolve(src, path.dirname(p), link), src)) {
                throw new Error("Assets contain a link outside the copied tree: " + p);
            }
        }
        manifest.set(p, kind);
    });
    // Do not merge, follow a destination link, or overwrite existing files.
    for (const [p, kind] of manifest) {
        const from = path.join(src, p), to = path.join(target, p);
        if (kind === "dir") await fsp.mkdir(to);
        else if (kind === "link") await fsp.symlink(await fsp.readlink(from), to);
        else await fsp.copyFile(from, to, fs.constants.COPYFILE_EXCL | fs.constants.COPYFILE_FICLONE);
        if (++copied === manifest.size || copied % 100 === 0) progress(copied, manifest.size);
    }
    // An interrupted transfer leaves the current assets selected. Do not
    // recursively delete a directory chosen by the user, even on rollback.
    for (const root of [src, target]) {
        let seen = 0;
        await walk(root, async (p, kind) => {
            if (manifest.get(p) !== kind) throw new Error("Assets changed during transfer: " + p);
            seen++;
        });
        if (seen !== manifest.size) throw new Error("Assets disappeared during transfer.");
    }
    for (const [p, kind] of manifest) {
        const from = path.join(src, p), to = path.join(target, p);
        if (kind === "file" && await digest(from) !== await digest(to)) throw new Error("File verification failed: " + p);
        if (kind === "link") {
            const link = await fsp.readlink(to);
            if (link !== await fsp.readlink(from) || path.isAbsolute(link) ||
                !within(path.resolve(target, path.dirname(p), link), target)) throw new Error("Link verification failed: " + p);
        }
    }
}
