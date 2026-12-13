// SPDX-FileCopyrightText: 2025 The BAR Lobby Authors
//
// SPDX-License-Identifier: MIT

import { reactive } from "vue";
import type { MapData, MapDownloadData } from "@main/content/maps/map-data";
import { db } from "@renderer/store/db";
import { EntityTable } from "dexie";
import { insufficientSpaceOf } from "@shared/disk-space";
import { notificationsApi } from "@renderer/api/notifications";
import { onContentSettled } from "@renderer/store/contents.store";

const MAP_IMAGE_FETCH_CONCURRENCY = 6;
const PRELOAD_MAP_IMAGE_LIMIT = 32;

export const mapsStore: {
    isInitialized: boolean;
    availableMapNames: Set<string>;
} = reactive({
    isInitialized: false,
    availableMapNames: new Set(),
});

export async function getRandomMap() {
    const mapCount = await db.maps.count();
    if (mapCount === 0) throw new Error("No maps available");
    const randomIndex = Math.floor(Math.random() * mapCount);
    const map = await db.maps.offset(randomIndex).first();
    return map;
}

export async function initMapsStore() {
    return init();
}

async function init() {
    if (mapsStore.isInitialized) {
        console.warn("Maps store is already initialized. Skipping initialization.");
        return;
    }
    window.maps.onMapAdded((springName: string) => {
        console.debug("Received map added event", springName);
        mapsStore.availableMapNames.add(springName);
        db.maps.where("springName").equals(springName).modify({ isInstalled: true });
        db.nonLiveMaps.where("springName").equals(springName).modify({ isInstalled: true });
    });
    window.maps.onMapDeleted((springName: string) => {
        console.debug("Received map deleted event", springName);
        mapsStore.availableMapNames.delete(springName);
        db.maps.where("springName").equals(springName).modify({ isInstalled: false });
        db.nonLiveMaps.where("springName").equals(springName).modify({ isInstalled: false });
    });
    // Chokidar takes 1-2 seconds longer than this to notice the file, so both paths are wired up and
    // whichever arrives first wins.
    onContentSettled((refs) => {
        for (const ref of refs) {
            if (ref.type !== "map") {
                continue;
            }

            if (ref.present) {
                mapsStore.availableMapNames.add(ref.id);
            } else {
                mapsStore.availableMapNames.delete(ref.id);
            }
        }
    });
    let installedOnDisk: string[] | undefined;
    try {
        installedOnDisk = await window.maps.getInstalledMapNames();
    } catch (error) {
        console.warn("Failed to read installed maps from disk, using cached install state", error);
        const [liveMaps, nonLiveMaps] = await Promise.all([db.maps.toArray(), db.nonLiveMaps.toArray()]);
        for (const map of liveMaps) {
            if (map.isInstalled) mapsStore.availableMapNames.add(map.springName);
        }
        for (const map of nonLiveMaps) {
            if (map.isInstalled) mapsStore.availableMapNames.add(map.springName);
        }
    }

    // The disk is the truth once read: a failed write leaves the db stale, not the store.
    if (installedOnDisk) {
        try {
            await applyInstalledMapNames(installedOnDisk);
        } catch (error) {
            console.warn("Failed to reconcile map install state from disk", error);
        }
    }

    mapsStore.isInitialized = true;
}

export async function refreshMapsStore() {
    await applyInstalledMapNames(await window.maps.getInstalledMapNames());
}

async function applyInstalledMapNames(names: string[]) {
    const installedOnDisk = new Set(names);
    mapsStore.availableMapNames = installedOnDisk;
    await db.transaction("rw", db.maps, db.nonLiveMaps, async () => {
        const [liveMaps, nonLiveMaps] = await Promise.all([db.maps.toArray(), db.nonLiveMaps.toArray()]);

        const changedLive = liveMaps
            .filter((map) => Boolean(map.isInstalled) !== installedOnDisk.has(map.springName))
            .map((map) => ({
                ...map,
                isInstalled: installedOnDisk.has(map.springName),
            }));
        if (changedLive.length > 0) {
            await db.maps.bulkPut(changedLive);
        }

        const changedNonLive = nonLiveMaps
            .filter((map) => Boolean(map.isInstalled) !== installedOnDisk.has(map.springName))
            .map((map) => ({
                ...map,
                isInstalled: installedOnDisk.has(map.springName),
            }));
        if (changedNonLive.length > 0) {
            await db.nonLiveMaps.bulkPut(changedNonLive);
        }
    });
}

function isDeepEqual(a: unknown, b: unknown): boolean {
    if (Object.is(a, b)) return true;
    if (typeof a !== "object" || typeof b !== "object" || a === null || b === null) return false;
    if (Array.isArray(a) || Array.isArray(b)) {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length) return false;
        return a.every((item, i) => isDeepEqual(item, b[i]));
    }
    const aObj = a as Record<string, unknown>;
    const bObj = b as Record<string, unknown>;
    const aKeys = Object.keys(aObj).filter((k) => aObj[k] !== undefined);
    const bKeys = Object.keys(bObj).filter((k) => bObj[k] !== undefined);
    if (aKeys.length !== bKeys.length) return false;
    return aKeys.every((key) => Object.prototype.hasOwnProperty.call(bObj, key) && isDeepEqual(aObj[key], bObj[key]));
}

function remoteMapFields(map: MapData): Record<string, unknown> {
    const rest: Record<string, unknown> = { ...map, isDownloading: false };
    delete rest.imagesBlob;
    delete rest.isFavorite;
    return rest;
}

export async function syncMapsMetadata() {
    const [liveMaps, nonLiveMaps] = await window.maps.fetchAllMaps();

    for (const map of liveMaps) {
        if (map.isInstalled) {
            mapsStore.availableMapNames.add(map.springName);
        }
    }
    for (const map of nonLiveMaps) {
        if (map.isInstalled) {
            mapsStore.availableMapNames.add(map.springName);
        }
    }

    await db.transaction("rw", db.maps, db.nonLiveMaps, async () => {
        const existingLiveMaps = await db.maps.bulkGet(liveMaps.map((map) => map.springName));
        const liveToWrite: MapData[] = [];

        for (let i = 0; i < liveMaps.length; i++) {
            const incoming = liveMaps[i];
            const existing = existingLiveMaps[i];
            if (!existing) {
                liveToWrite.push({ ...incoming, isDownloading: false });
            } else if (existing.isDownloading !== false || !isDeepEqual(remoteMapFields(existing), remoteMapFields(incoming))) {
                const { imagesBlob, isFavorite } = existing;
                liveToWrite.push({
                    ...incoming,
                    ...(imagesBlob !== undefined ? { imagesBlob } : {}),
                    ...(isFavorite !== undefined ? { isFavorite } : {}),
                    isDownloading: false,
                });
            }
        }

        if (liveToWrite.length > 0) {
            await db.maps.bulkPut(liveToWrite);
        }

        const existingNonLive = await db.nonLiveMaps.toArray();
        const existingNonLiveByName = new Map(existingNonLive.map((map) => [map.springName, map]));
        const incomingNonLiveNames = new Set(nonLiveMaps.map((map) => map.springName));
        const nonLiveToWrite: MapDownloadData[] = [];

        for (const incoming of nonLiveMaps) {
            const existing = existingNonLiveByName.get(incoming.springName);
            if (!existing) {
                nonLiveToWrite.push({ ...incoming, isDownloading: false });
            } else if (existing.isInstalled !== incoming.isInstalled || existing.isDownloading !== false) {
                nonLiveToWrite.push({ ...existing, ...incoming, isDownloading: false });
            }
        }

        for (const existing of existingNonLive) {
            if (!incomingNonLiveNames.has(existing.springName) && existing.isInstalled !== false) {
                nonLiveToWrite.push({ ...existing, isInstalled: false });
            }
        }

        if (nonLiveToWrite.length > 0) {
            await db.nonLiveMaps.bulkPut(nonLiveToWrite);
        }
    });
}

//TODO We need to support updating map images when reference in map metadata changes.
export async function fetchMissingMapImages() {
    const maps = await db.maps.toArray();
    const missingImages = maps.filter((map) => !map.imagesBlob?.preview);

    const installedMaps = missingImages.filter((map) => map.isInstalled);
    const priorityMaps = uniqueMaps(installedMaps.concat(missingImages)).slice(0, PRELOAD_MAP_IMAGE_LIMIT);
    const priorityMapNames = new Set(priorityMaps.map((map) => map.springName));
    const backgroundMaps = missingImages.filter((map) => !priorityMapNames.has(map.springName));

    const priorityResults = await fetchMapImagesLimited(priorityMaps);

    if (backgroundMaps.length > 0) {
        fetchMapImagesLimited(backgroundMaps).catch((error) => console.error("Failed to fetch background map images", error));
    }

    return priorityResults;
}

function uniqueMaps(maps: MapData[]) {
    const seen = new Set<string>();
    return maps.filter((map) => {
        if (seen.has(map.springName)) return false;
        seen.add(map.springName);
        return true;
    });
}

async function fetchMapImagesLimited(maps: MapData[]) {
    const results: PromiseSettledResult<void>[] = [];
    let nextIndex = 0;
    const workerCount = Math.min(MAP_IMAGE_FETCH_CONCURRENCY, maps.length);

    async function worker() {
        while (nextIndex < maps.length) {
            const currentIndex = nextIndex++;
            try {
                results[currentIndex] = { status: "fulfilled", value: await fetchMapImages(maps[currentIndex]) };
            } catch (reason) {
                results[currentIndex] = { status: "rejected", reason };
            }
        }
    }

    await Promise.all(Array.from({ length: workerCount }, worker));
    return results;
}

async function fetchMapImages(map: MapData) {
    if (map.imagesBlob?.preview) return;
    if (!map.images?.preview) {
        console.error("No preview image source for map", map.springName);
        return;
    }
    const arrayBuffer = await window.maps.fetchMapImages(map.images.preview);
    if (!arrayBuffer) {
        console.error("Failed to fetch map images", map.springName);
        return;
    }
    await db.maps.update(map.springName, { imagesBlob: { preview: new Blob([arrayBuffer], { type: "image/webp" }) } });
    console.debug("Updated map images ", map.springName);
}

//TODO: the MapsAPI already includes a multiple-map version request we can use to extend this
export async function downloadMap(springName: string) {
    let dbDelegate: EntityTable<MapData, "springName"> | EntityTable<MapDownloadData, "springName"> = db.maps;

    const mapIsLive = await db.maps.get(springName);

    if (!mapIsLive) {
        dbDelegate = db.nonLiveMaps;
        const isInNonLiveDB = await db.nonLiveMaps.get(springName);
        if (!isInNonLiveDB) {
            db.nonLiveMaps.put({
                springName: springName,
                isDownloading: false,
                isInstalled: false,
            } satisfies MapDownloadData);
        }
    }

    dbDelegate.update(springName, { isDownloading: true });
    await window.maps
        .downloadMap(springName)
        .then(() => {
            dbDelegate.update(springName, { isInstalled: true, isDownloading: false });
        })
        .catch((error) => {
            console.error("Failed to download map:", springName, error);
            if (!insufficientSpaceOf(error)) notificationsApi.alert({ text: "Map download failed.", severity: "error" });
            dbDelegate.update(springName, { isDownloading: false });
        });
}
