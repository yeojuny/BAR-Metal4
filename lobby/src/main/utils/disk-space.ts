// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
// SPDX-License-Identifier: MIT

import fs from "fs";
import path from "path";
import { logger } from "@main/utils/logger";
import { InsufficientSpaceError } from "@shared/disk-space";

const log = logger("disk-space.ts");

// For a new directory, use the nearest existing parent on the target volume.
// Never substitute a different volume for an unavailable external macOS mount.
async function freeBytes(destination: string) {
    let current = path.resolve(destination);
    for (;;) {
        try {
            const { bavail, bsize } = await fs.promises.statfs(current);
            return bavail * bsize; // bfree also counts blocks reserved for the system.
        } catch (error) {
            const parent = path.dirname(current);
            if ((error as NodeJS.ErrnoException).code !== "ENOENT" || parent === current ||
                (process.platform === "darwin" && parent === "/Volumes")) throw error;
            current = parent;
        }
    }
}

export async function assertFreeSpace(destination: string, neededBytes: number) {
    let free: number;
    try {
        free = await freeBytes(destination);
    } catch (error) {
        log.warn(`Could not read free space for ${destination}, continuing anyway`, error);
        return;
    }
    if (free < neededBytes) {
        throw new InsufficientSpaceError({ path: destination, freeBytes: free, neededBytes });
    }
}
