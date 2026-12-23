# BAR Metal4 1.12.88: source correction 1

This is a source-only erratum, **not an app update**. The signed 1.12.88 app, its checksum, the Homebrew cask, game content, renderer defaults and the original release tag are unchanged. No performance gain is attributed to this correction. The one-line renderer delta is available as [a standalone patch](distribution/source-corrections/1.12.88-world-sensor.patch).

## Which source to use

Use this tag (v1.12.88-source.1) to obtain the corrected world-sensor translation unit. The original v1.12.88 tag and first attached source tarball are retained as originally published. For a checkout or the content of that original tarball, apply the linked patch from the source tree root. This reproduces the corrected engine file, not all of this erratum's documentation. Do not use the original source archive as evidence that the installed binary enforced a 32-to-4096 circle gate.

| Item | SHA-256 |
| --- | --- |
| Original 1.12.88 application ZIP (unchanged) | 82165ad34b249844c4beda91ff3ec2c6cb20f6630fb506d0e95ca13f99ef5f8e |
| Distributed native engine (unchanged) | e1f14ae9fd785712ce11e002ba21cd33a892aa1dd5dc6296b0a371a1f89c1231 |
| Original attached source archive, before this correction | eba7f46bc1aaef4cdeeadb9734806cc83eed5f561cac596b8af01641b485b03f |
| Original flat-tree Metal4Sensor31657CircleNative.mm | ef739727cc7833e9bfef2376eb04088519b4106095ddde8ba3e973d1ce5a7a5c |
| Corrected Metal4Sensor31657CircleNative.mm | 2b2be92466653f9625fdb526b46a4069dabcdac3cc6a695154bc4d6974514c5a |
| Original compiled world-sensor object, 1,145,680 bytes | 80a219a6650c771362bcd3768ec6cf212fcb17107551ab995d75cf4d07a73cd5 |
| Standalone patch | b4f65d7817a461057dd5539eb6fe4051f17eb2585091fd769b2224ee218051be |

The 1.12.88 package reused a compiled world-sensor object from an earlier count-free experiment. Its actual input checks for a **positive instance count**, not a 32–4096 interval. The producer still checks matching per-circle inputs, the supported render shape, finite values, and actual frame allocation budgets. An opt-in capture of the distributed executable observed both 1 and 100 rows at 125 and 61 sectors. The shipping switch remains off by default. This concerns world sensor circles, **not** the separate radar/jammer preview implementation updated in 1.12.88.

## What the audit establishes

The initial packaging check matched 77 files in the *last* compiler overlay. Only the preview object was freshly compiled for the final cumulative step; other objects were inherited from previous archives. Comparing the final overlay alone therefore missed the world-sensor input. We followed the original compile overlay and matched the retained world-sensor object byte-for-byte to the final link archive. Against the public 1.12.87 world archive, nine of 91 members changed; primary source and object lineage for those nine were checked. Across 33 engine paths changed since public 1.12.87, the audit traced 14 translation units (13 public source matches plus the corrected sensor) and 19 headers. Four extra shader/support headers were resolved from their actual ordered include directories, not inferred from the final overlay. The original and linked object bytes matched for all 14 translation units. A separate dependency-preprocessor pass reviewed eight translation units; this is not an all-engine compiler, SDK or generated-file closure. The only primary-source mismatch identified in that examined set is the single line corrected here.

This does **not** establish a bit-for-bit clean reconstruction of the entire executable. In particular, some reused objects were compiled with earlier header revisions (including WorldOverlayRenderer, WeaponRangeNative, RuntimeNative and ScreenNative declarations). The flat tree is not a per-object header overlay, compiler or SDK archive. The historical checkpoint patches/manifests describe their own snapshots and must not be taken as stronger proof for this release. No clean relink, graphics or cross-machine performance test is claimed by this erratum.

한국어: 공개 소스에 남아 있던 32–4,096 조건을 실제 배포 바이너리에 쓰인 ‘1개 이상’으로 바로잡았습니다. 정정 대상은 소스 한 줄이며 설치 앱·기본값·Homebrew 버전은 바뀌지 않습니다. 과거 헤더 및 빌드 환경까지 포함한 전체 바이너리의 완전 재현을 보증하는 태그는 아닙니다.
