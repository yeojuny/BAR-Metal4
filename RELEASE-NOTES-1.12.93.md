# BAR Metal4 1.12.93

This experimental Apple Silicon single-player release adds five ordinary rendering changes: eligible track material payload efficiency, SSAO sampler reuse, retired grass uniform uploads, and retired Bloom/SSAO argument table reuse. Rendering content, gameplay rules and lobby remain unchanged. Full-app pixel parity remains unverified; no universal FPS improvement is claimed.

On the qualified Mac Studio M1 Ultra / Mac13,2 / OS build 26D5036l, the normal auto profile includes the same track-material flag used in testing. The explicit off profile omits it; four compiled resource-reuse paths remain in the binary. Use 1.12.92 for a complete rollback.

See the [source guide](distribution/renderer-source-1.12.93/README.md), NOTICE and checksum file. The source includes the exact cumulative inputs and compiler/link recipes. Byte identity on a new toolchain is not guaranteed.
