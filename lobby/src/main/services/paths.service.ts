// SPDX-FileCopyrightText: 2026 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { BrowserWindow, dialog } from "electron";
import { setAssetsPath, getAssetsPath, STATE_PATH } from "@main/config/app";
import { settingsService } from "./settings.service";
import { contentAPI } from "@main/content/content-api";
import { ipcMain, BarIpcWebContents } from "@main/typed-ipc";
import { withContentWrite } from "@main/content/content-write-coordinator";
import { isUnsettled } from "@main/content/content-state";
import { checkNewAssetsRoot, copyVerifiedAssets } from "./verified-assets-copy";

let changing = false;

async function switchPath(chosen: string, transfer: boolean, webContents: BarIpcWebContents) {
    if (changing || contentAPI.state().some(isUnsettled)) throw new Error("Wait for current content transfers to finish.");
    if (process.env.BAR_ASSETS_PATH && process.env.BAR_METAL4_MANAGED_ASSETS_PATH !== "1") {
        throw new Error("An explicit BAR_ASSETS_PATH override is active; remove it before changing the saved location.");
    }
    changing = true;
    try {
        const old = getAssetsPath();
        const saved = settingsService.getSettings().assetsPath;
        const next = await checkNewAssetsRoot(old, chosen, STATE_PATH, transfer);
        if (transfer) {
            await withContentWrite(old, (src) => copyVerifiedAssets(src, next,
                (copied, total) => webContents.send("paths:copyProgress", { copied, total })));
        }
        // Reinitialization can itself schedule content writes; do not hold the
        // source writer lock here. Keep the old folder and settings as fallback.
        setAssetsPath(next);
        try {
            await contentAPI.reinit();
            await settingsService.updateSettings({ assetsPath: next });
        } catch (err) {
            setAssetsPath(old);
            try {
                await settingsService.updateSettings({ assetsPath: saved });
            } finally {
                await contentAPI.reinit();
            }
            throw err;
        }
    } finally {
        changing = false;
    }
}

function registerIpcHandlers(webContents: BarIpcWebContents) {
    ipcMain.handle("paths:selectFolder", async () => {
        const { canceled, filePaths } = await dialog.showOpenDialog({
            defaultPath: getAssetsPath(),
            properties: ["openDirectory"],
        });
        return canceled ? null : filePaths[0];
    });

    // The taskbar still appears over a borderless window while a native dialog is open. Only an
    // in-app picker would avoid that.
    ipcMain.handle("paths:selectImages", async (event) => {
        const parent = BrowserWindow.fromWebContents(event.sender);
        const options = {
            properties: ["openFile", "multiSelections"] as const,
            filters: [{ name: "Images", extensions: ["png", "jpg", "jpeg"] }],
        };
        const { canceled, filePaths } = parent
            ? await dialog.showOpenDialog(parent, { ...options, properties: [...options.properties] })
            : await dialog.showOpenDialog({ ...options, properties: [...options.properties] });

        return canceled ? [] : filePaths;
    });

    // Older renderers may still invoke Move. Keeping the original is
    // intentional: selecting a directory is not proof the app owns every file.
    ipcMain.handle("paths:moveAndChangePath", (_, dest: string) => switchPath(dest, true, webContents));
    ipcMain.handle("paths:copyAndChangePath", (_, dest: string) => switchPath(dest, true, webContents));
    ipcMain.handle("paths:changePath", (_, dest: string) => switchPath(dest, false, webContents));

    ipcMain.handle("paths:getCurrentAssetsPath", () => getAssetsPath());
}

export const pathsService = { registerIpcHandlers };
