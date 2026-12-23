# BAR Metal4 1.12.88

Source parent: the 086 source checkpoint (v1.12.87-checkpoint.20261222) above the v1.12.87 distribution. The published package contains the exact signed arm64 cumulative engine used for the reported tests. A single renderer archive member changed versus the tested 086 engine; the other 90 were byte-identical. The cumulative shader and native source are present in the engine tree. Source matches the compiler overlay inputs; bit-identical fresh-toolchain reproduction has not been established.

The original lobby, upstream game recipe, and RAW widget adapters are unchanged. The wrapper activates twelve tested optional routes only on the qualified M1 Ultra Mac Studio and driver build; `BAR_METAL4_VERIFIED_PROFILE=off` clears them on any host. Unknown devices keep those switches off. No new profiling, content upload or telemetry is enabled. Game maps and content are fetched by the normal official preparation workflow.
