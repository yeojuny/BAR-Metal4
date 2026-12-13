import { afterEach, beforeEach, describe, expect, it, vi } from "vitest";
import * as fs from "node:fs/promises";
import path from "node:path";
import os from "node:os";
const st = vi.hoisted(() => ({ roots: [] as string[], state: "", parsed: [] as string[] }));
vi.mock("@main/config/app", () => ({ getMapsPaths: () => st.roots, get STATE_PATH() {return st.state;} }));
vi.mock("@main/utils/logger", () => ({ logger: () => ({ debug: vi.fn(), info: vi.fn(), warn: vi.fn(), error: vi.fn() }) }));
vi.mock("@main/utils/checksums", () => ({ calcChecksum: vi.fn(), holdChecksums: (work: () => unknown) => work() }));
vi.mock("@main/content/engine/engine-provider", () => ({ engineProvider: { getDefaultEngine: () => undefined } }));
vi.mock("@main/content/pr-downloader", () => ({ PrDownloaderAPI: class { availableVersions = new Map(); } }));
vi.mock("$/map-parser/ultrasimple-map-parser", () => ({ UltraSimpleMapParser: class {
    async parseMap(p: string) {
        st.parsed.push(p);
        return {springName: await (await import("node:fs/promises")).readFile(p,"utf8")};
    }
} }));
import { MapProvider } from "@main/content/maps/map-provider";
describe("persisted map names", () => {
    let tmp: string;
    beforeEach(async () => {
        tmp = await fs.mkdtemp(path.join(os.tmpdir(),"map-provider-persist-"));
        st.state = path.join(tmp,"state");
        st.roots = [path.join(tmp,"primary"), path.join(tmp,"fallback")];
        st.parsed.length = 0;
        await Promise.all(st.roots.map(d => fs.mkdir(d)));
    });
    afterEach(async () => { await fs.rm(tmp, { recursive: true, force: true }); });
    it("reuses unchanged names across instances, but rejects a same-size same-mtime replacement", async () => {
        const file = path.join(st.roots[0],"map.sd7");
        const temp = path.join(st.roots[0],"replace.tmp");
        const time = new Date(1700000000000);
        await fs.writeFile(file,"Map A"); await fs.utimes(file,time,time);
        await new MapProvider().syncMaps();
        expect(st.parsed).toEqual([file]);
        const unchanged = new MapProvider(); await unchanged.syncMaps();
        expect(unchanged.isVersionInstalled("Map A")).toBe(true);
        expect(st.parsed).toEqual([file]);
        await fs.writeFile(temp,"Map B"); await fs.utimes(temp,time,time); await fs.rename(temp,file);
        const replaced = new MapProvider(); await replaced.syncMaps();
        expect(st.parsed).toEqual([file,file]);
        expect(replaced.isVersionInstalled("Map A")).toBe(false);
        expect(replaced.isVersionInstalled("Map B")).toBe(true);
    });
    it("keeps root precedence and falls back if the primary archive disappears", async () => {
        const primary=path.join(st.roots[0],"map.sd7"), fallback=path.join(st.roots[1],"map.sd7");
        await fs.writeFile(primary,"Map A"); await fs.writeFile(fallback,"Map B");
        await new MapProvider().syncMaps();
        const p = new MapProvider(); await p.syncMaps();
        expect(st.parsed).toEqual([primary]);
        expect(p.isVersionInstalled("Map A")).toBe(true);
        expect(p.isVersionInstalled("Map B")).toBe(false);
        await fs.unlink(primary);
        const q = new MapProvider(); await q.syncMaps();
        expect(st.parsed).toEqual([primary,fallback]);
        expect(q.isVersionInstalled("Map B")).toBe(true);
    });
    it("rebuilds a corrupt cache instead of dropping available maps", async () => {
        const file=path.join(st.roots[0],"map.sd7"), cache=path.join(st.state,"cache","metal4-map-index.json");
        await fs.writeFile(file,"Map A");
        await fs.mkdir(path.dirname(cache),{recursive:true});
        await fs.writeFile(cache,"{");
        const p=new MapProvider(); await p.syncMaps();
        expect(p.isVersionInstalled("Map A")).toBe(true);
        expect(JSON.parse(await fs.readFile(cache,"utf8")).version).toBe(1);
    });
});
