import "@main/single-instance";
import { shutdownContentWriters } from "@main/content/content-write-coordinator";
import { chobbyService, chobbyProcess } from "@main/services/chobby.service";
import { gameAPI } from "@main/game/game";
// SPDX-FileCopyrightText: 2025 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT


import { app, BrowserWindow, dialog, net, protocol, session } from "electron";
import path from "path";
import url from "url";
import netFromNode from "node:net";

import { createWindow, windowIcon } from "@main/main-window";
import { installAppImageDesktopEntry } from "@main/desktop-integration";
import { installApplicationMenu } from "@main/browser-behaviours";
import { settingsService } from "./services/settings.service";
import { customLobbiesService } from "./services/custom-lobbies.service";
import { infoService } from "./services/info.service";
import { logService } from "@main/services/log.service";
import contentService from "./services/content.service";
import { contentAPI } from "@main/content/content-api";
import engineService from "./services/engine.service";
import mapsService from "./services/maps.service";
import gameService from "./services/game.service";
import { logger } from "./utils/logger";
import { APP_NAME, SCENARIO_IMAGE_PATH, setAssetsPath } from "./config/app";
import { shellService } from "@main/services/shell.service";
import replaysService from "@main/services/replays.service";
import { miscService } from "@main/services/news.service";
import autoUpdaterService from "@main/services/auto-updater.service";
import { authService } from "@main/services/auth.service";
import { tachyonService } from "@main/services/tachyon.service";
import { typedWebContents } from "@main/typed-ipc";
import { navigationService } from "@main/services/navigation.service";
import { pathsService } from "./services/paths.service";
import { configService } from "./services/config.service";
import { reconcileCustomServers } from "@shared/lobby-server";

// Enable happy eyeballs for IPv6/IPv4 dual stack.
netFromNode.setDefaultAutoSelectFamily(true);

const log = logger("main/index.ts");
log.info("Starting Electron main process");
log.info("App instance lock acquired successfully.");

if (process.env.NODE_ENV !== "production") {
    if (process.platform === "win32") {
        process.on("message", (data) => {
            if (data === "graceful-exit") {
                app.quit();
            }
        });
    } else {
        process.on("SIGTERM", () => {
            app.quit();
        });
    }
}

protocol.registerSchemesAsPrivileged([
    {
        scheme: "bar",
        privileges: {
            bypassCSP: true,
        },
    },
]);

function registerBarFileProtocol() {
    protocol.handle("bar", (request) => {
        try {
            const decodedUrl = decodeURIComponent(request.url);
            const filePath = decodedUrl.slice("bar://".length);
            // Security Check: Ensure the file is within the content folder
            const resolvedFilePath = path.resolve(filePath);
            const whitelistedPaths = [SCENARIO_IMAGE_PATH];
            if (!whitelistedPaths.some((p) => resolvedFilePath.startsWith(p + path.sep))) {
                log.error(`Attempt to access file outside whitelisted paths: ${resolvedFilePath}`);
                return new Response();
            }
            return net.fetch(url.pathToFileURL(resolvedFilePath).toString());
        } catch (err) {
            log.error(err);
            return new Response();
        }
    });
}

app.setName(APP_NAME);
let stopping = false;
let stopped = false;
app.on("before-quit", (event) => {
    if (stopped) return;
    event.preventDefault();
    if (stopping) return;
    stopping = true;
    Promise.all([shutdownContentWriters(), gameAPI.stopOwnedNativeEngine(), chobbyProcess.stop()]).then(() => {
        stopped = true;
        app.quit();
    }).catch((error: unknown) => {
        stopping = false;
        if (chobbyProcess.state.phase === "starting" || chobbyProcess.state.phase === "running") chobbyProcess.failed(error);
        log.error(`Owned processes did not close; launcher retained: ${String(error)}`);
        if (app.isReady()) {
            for (const window of BrowserWindow.getAllWindows()) {
                if (!window.isDestroyed()) { window.show(); window.focus(); }
            }
            void dialog.showMessageBox({
                type: "error", title: "BAR could not finish quitting",
                message: "An owned engine or content writer has not closed.",
                detail: "The launcher is retained. Retry quit after the process closes.\n\n" + String(error),
                buttons: ["OK"],
            }).catch((failure: unknown) => log.error(`Could not display shutdown failure: ${String(failure)}`));
        }
    });
});
app.on("window-all-closed", () => app.quit());

// Security
app.enableSandbox();

// Command line switches
app.commandLine.appendSwitch("disable-features", "HardwareMediaKeyHandling,MediaSessionService");
app.commandLine.appendSwitch("disable-pinch", "1");

app.whenReady().then(async () => {
    installApplicationMenu();
    registerBarFileProtocol();
    if (process.env.NODE_ENV !== "production") {
        try {
            // await installExtension(VUEJS_DEVTOOLS);
        } catch (err) {
            log.error("Vue Devtools failed to install:", err?.toString());
        }
    }
    // Define CSP for all webContents
    session.defaultSession.webRequest.onHeadersReceived((details, callback) => {
        const csp = {
            "default-src": ["'self'"],
            "style-src": ["'self'", "'unsafe-inline'"],
            "img-src": ["'self'", "blob:", "data:"],
            "media-src": ["'self'", "data:"],
        };
        // Those additional rules are needed when vue dev tools are injected.
        if (MAIN_WINDOW_VITE_DEV_SERVER_URL) {
            csp["img-src"].push("https://vue-i18n.intlify.dev/");
            csp["script-src"] = ["'self'", "'unsafe-inline'"];
            csp["font-src"] = ["'self'", "https://fonts.gstatic.com/"];
        }
        const cspHeader = Object.entries(csp)
            .map(([k, v]) => [k, ...v].join(" "))
            .join("; ");
        callback({
            responseHeaders: {
                ...details.responseHeaders,
                "Content-Security-Policy": [cspHeader],
            },
        });
    });
    // Initialize services
    // Config is fetched first because it contains URLs and other values that other services may depend on.
    await configService.init();
    await settingsService.init();
    const { lobbyServerOverride, customServerList } = settingsService.getSettings();
    const reconciledServers = reconcileCustomServers(lobbyServerOverride, customServerList, configService.getConfig().defaultServers);
    if (reconciledServers.join("\n") !== customServerList.join("\n")) {
        await settingsService.updateSettings({ customServerList: reconciledServers });
    }
    await customLobbiesService.init();
    const savedAssetsPath = settingsService.getSettings().assetsPath;
    if (savedAssetsPath && !process.env.BAR_ASSETS_PATH) {
        setAssetsPath(savedAssetsPath);
    }
    // A saved assets path can point somewhere unavailable, and the screen that lets the user repoint it
    // cannot appear if this throws on the way to creating the window.
    try {
        await contentAPI.init();
    } catch (err) {
        log.error("Content initialisation failed, starting anyway so the assets path can be changed", err);
    }
    await Promise.all([authService.init(), replaysService.init(), autoUpdaterService.init()]);

    if (process.platform === "linux") installAppImageDesktopEntry(windowIcon());
    const mainWindow = createWindow();
    mainWindow.on("close", (event) => {
        if (stopped) return;
        // Keep a recoverable parent until all owned close/drain operations succeeded.
        event.preventDefault();
        app.quit();
    });
    const webContents = typedWebContents(mainWindow.webContents);
    // Handlers may need the webContents to send events
    configService.registerIpcHandlers();
    logService.registerIpcHandlers();
    infoService.registerIpcHandlers();
    settingsService.registerIpcHandlers();
    customLobbiesService.registerIpcHandlers();
    authService.registerIpcHandlers(webContents);
    tachyonService.registerIpcHandlers(webContents);
    replaysService.registerIpcHandlers(webContents);
    contentService.registerIpcHandlers(webContents);
    engineService.registerIpcHandlers();
    gameService.registerIpcHandlers(webContents);
    chobbyService.registerIpcHandlers(webContents);
    mapsService.registerIpcHandlers(webContents);
    shellService.registerIpcHandlers();
    miscService.registerIpcHandlers();
    autoUpdaterService.registerIpcHandlers();
    navigationService.registerIpcHandlers(webContents);
    pathsService.registerIpcHandlers(webContents);
});
