// SPDX-FileCopyrightText: 2025 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import * as fs from "fs";
import * as path from "path";
import { randomUUID } from "node:crypto";

import { MapData } from "@main/content/maps/map-data";
import { logger } from "@main/utils/logger";
import { Signal } from "$/jaz-ts-utils/signal";
import { PrDownloaderAPI } from "@main/content/pr-downloader";
import { getMapsPaths, STATE_PATH } from "@main/config/app";
import chokidar, { FSWatcher } from "chokidar";
import { UltraSimpleMapParser } from "$/map-parser/ultrasimple-map-parser";
import { removeFromArray } from "$/jaz-ts-utils/object";
import { engineProvider } from "@main/content/engine/engine-provider";
import { calcChecksum, holdChecksums } from "@main/utils/checksums";

const log = logger("map-provider.ts");

type ArchiveIdentity = { springName: string; stamp: string };
const MAP_CACHE_VERSION = 1;

async function archiveStamp(filePath: string): Promise<string> {
    const { dev, ino, size, mtimeNs, ctimeNs } = await fs.promises.stat(filePath, { bigint: true });
    return `${dev}:${ino}:${size}:${mtimeNs}:${ctimeNs}`;
}

export class MapProvider extends PrDownloaderAPI<string, MapData> {
    public mapNameFileNameLookup: { [springName: string]: string | undefined } = Object.create(null);
    private archiveNames = new Map<string, ArchiveIdentity>();
    private selectedArchives = new Map<string, ArchiveIdentity>();
    private readonly cachePath = STATE_PATH ? path.join(STATE_PATH, "cache", "metal4-map-index.json") : undefined;
    private lastStored: string | undefined;

    private async loadArchiveNames(): Promise<void> {
        if (!this.cachePath || this.lastStored !== undefined) return;
        this.lastStored = "";
        try {
            const raw = await fs.promises.readFile(this.cachePath, "utf8");
            const stored = JSON.parse(raw);
            if (stored.version !== MAP_CACHE_VERSION || !Array.isArray(stored.entries)) return;
            for (const entry of stored.entries) {
                if (!Array.isArray(entry) || entry.length !== 2) continue;
                const [file, data] = entry;
                if (typeof file === "string" && data && typeof data.stamp === "string" && typeof data.springName === "string" && data.springName.length) {
                    this.archiveNames.set(file, { stamp: data.stamp, springName: data.springName });
                }
            }
            this.lastStored = raw;
        } catch (err) {
            if ((err as NodeJS.ErrnoException).code !== "ENOENT") log.warn("Ignoring unreadable map-name cache", err);
        }
    }

    private async storeArchiveNames(archives: Map<string, ArchiveIdentity>): Promise<void> {
        if (!this.cachePath) return;
        const raw = JSON.stringify({ version: MAP_CACHE_VERSION, entries: Array.from(archives) });
        if (raw === this.lastStored) return;
        const tmp = `${this.cachePath}.${randomUUID()}.tmp`;
        try {
            await fs.promises.mkdir(path.dirname(this.cachePath), { recursive: true });
            await fs.promises.writeFile(tmp, raw, { flag: "wx" });
            await fs.promises.rename(tmp, this.cachePath);
            this.lastStored = raw;
        } catch (err) {
            log.warn("Could not persist the map-name cache", err);
            await fs.promises.rm(tmp, { force: true }).catch(() => undefined);
        }
    }

    public readonly onMapAdded: Signal<string> = new Signal();
    public readonly onMapDeleted: Signal<string> = new Signal();

    private watcher?: FSWatcher;
    private mapsWork: Promise<void> = Promise.resolve();

    public override async init() {
        await this.syncMaps();
        await this.startWatchingMapFolder();

        engineProvider.onDownloadComplete.add((downloadInfo) => {
            for (const [mapName, fileName] of Object.entries(this.mapNameFileNameLookup)) {
                if (fileName) {
                    calcChecksum(downloadInfo.name, mapName);
                }
            }
        });

        return super.init();
    }

    public async reinit() {
        for (const mapsDir of getMapsPaths()) {
            await fs.promises.mkdir(mapsDir, { recursive: true });
        }
        this.mapNameFileNameLookup = Object.create(null);
        this.archiveNames.clear();
        this.selectedArchives.clear();
        this.availableVersions.clear();
        await this.init();
    }

    // Only writer of the springName lookups. Our own downloads and removals need it visible the moment
    // they return; the watcher calls it for files the user added or deleted behind our back.
    public syncMaps(): Promise<void> {
        return this.serialise(() => this.reconcileMaps());
    }

    // One piece of work at a time, never inside a pass that started earlier: a reconcile that already
    // listed the directory cannot report a later change, and identifying an archive holds it open, so a
    // removal overlapping a reconcile fails on Windows.
    private serialise<T>(work: () => Promise<T>): Promise<T> {
        const result = this.mapsWork.then(work);
        this.mapsWork = result.then(
            () => undefined,
            (err) => log.error("Maps directory work failed", err)
        );

        return result;
    }

    private async reconcileMaps() {
        await this.loadArchiveNames();
        const onDisk = new Map<string, string>();

        // toReversed keeps the precedence order: higher precedence visited later, so it wins.
        for (const mapsDir of getMapsPaths().toReversed()) {
            let entries: string[];
            try {
                entries = await fs.promises.readdir(mapsDir);
            } catch {
                continue; // dir may not exist yet (e.g. before first path confirmation)
            }

            for (const fileName of entries.filter((entry) => entry.endsWith(".sd7"))) {
                // Updating an existing Map key keeps its original insertion position.
                // Move shadowing entries to their true directory precedence for alias selection.
                onDisk.delete(fileName);
                onDisk.set(fileName, path.join(mapsDir, fileName));
            }
        }

        // Membership is a property of a map name, not of any single archive.
        // Build the complete index before notifying consumers. This also handles renames
        // observed as a removal and addition in the same pass without toggling installation.
        const archives = new Map<string, ArchiveIdentity>();
        const selected = new Map<string, ArchiveIdentity>();
        const names: typeof this.mapNameFileNameLookup = Object.create(null);
        for (const [fileName, filePath] of onDisk) {
            try {
                const stamp = await archiveStamp(filePath);
                const cached = this.archiveNames.get(filePath);
                // Same path need not mean same archive. Keep unchanged records shared so a
                // replacement is visible even when the new archive reports the same springName.
                const archive = cached?.stamp === stamp ? cached : { stamp, springName: await this.getMapNameFromFile(filePath) };
                if (archive !== cached && (await archiveStamp(filePath)) !== stamp) continue;
                archives.set(filePath, archive);
                selected.set(archive.springName, archive);
                names[archive.springName] = fileName;
            } catch (err) {
                // May have vanished or still be getting written; retry in a later pass.
                log.warn(`Could not identify ${filePath} yet: ${err}`);
            }
        }

        const previous = this.mapNameFileNameLookup;
        const previousArchives = this.selectedArchives;
        this.archiveNames = archives;
        this.selectedArchives = selected;
        this.mapNameFileNameLookup = names;
        for (const springName of Object.keys(previous)) {
            if (names[springName] === undefined) {
                log.debug(`Map gone: ${springName}`);
                this.onMapDeleted.dispatch(springName);
            }
        }
        for (const springName of Object.keys(names)) {
            if (previous[springName] === undefined) {
                log.debug(`Map found: ${springName}`);
                this.onMapAdded.dispatch(springName);
            }
            if (previousArchives.get(springName) !== selected.get(springName)) {
                const engine = engineProvider.getDefaultEngine();
                if (engine?.installed) calcChecksum(engine.id, springName);
            }
        }

        await this.storeArchiveNames(archives);
        log.info(`${Object.keys(this.mapNameFileNameLookup).length} maps installed`);
    }

    ultraSimpleMapParser = new UltraSimpleMapParser();
    protected async getMapNameFromFile(filePath: string) {
        const parsedMap = await this.ultraSimpleMapParser.parseMap(filePath);
        return parsedMap.springName;
    }

    protected async startWatchingMapFolder() {
        await this.watcher?.close();
        this.watcher = chokidar
            .watch(getMapsPaths().slice(), {
                ignoreInitial: true, //ignore the initial scan
                awaitWriteFinish: true, //wait for the file to be fully written before emitting the event
            })
            .on("all", (_event, filepath) => {
                if (!filepath.endsWith("sd7")) {
                    return;
                }

                void this.syncMaps();
            });
    }

    public isVersionInstalled(springName: string): boolean {
        return this.mapNameFileNameLookup[springName] !== undefined;
    }

    public async downloadMaps(springNames: string[]) {
        const wanted = springNames.filter((springName) => !this.isVersionInstalled(springName));
        if (wanted.length === 0) return;

        const downloadInfo = await this.downloadContent("map", wanted);
        removeFromArray(this.currentDownloads, downloadInfo);
        await this.syncMaps();
        this.onDownloadComplete.dispatch(downloadInfo);
    }

    public async downloadMap(springName: string) {
        return this.downloadMaps([springName]);
    }

    public async uninstallVersion(version: MapData | string) {
        const springName = typeof version === "string" ? version : version.springName;
        const fileName = typeof version === "string" ? this.mapNameFileNameLookup[springName] : version.filename;

        if (!fileName) {
            throw new Error(`No installed map file for: ${springName}`);
        }

        await this.serialise(() =>
            holdChecksums(async () => {
                for (const mapsDir of getMapsPaths()) {
                    await fs.promises.rm(path.join(mapsDir, fileName), { force: true });
                }
            })
        );
        await this.syncMaps();
    }
}

export const mapProvider = new MapProvider();
