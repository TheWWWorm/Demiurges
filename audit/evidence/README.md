# Retained audit evidence

The files here are authored reproduction programs, compact observed results, and source-review notes. Original executables, extracted assets, decompiled source, dependencies, and large replay corpora remain outside the audit. Original executable fingerprints and locations are in [reference-manifest.json](../reference-manifest.json).

| Owner | Evidence and commands |
| --- | --- |
| Red and lifecycle | [red/README.md](red/README.md) |
| Blue and removal | [blue/README.md](blue/README.md) |
| Green and creature damage | [green/README.md](green/README.md) |
| Black and combat | [black/README.md](black/README.md) |
| White, artifacts, control and Plane | [white-artifacts/README.md](white-artifacts/README.md) |
| Native simulation, specialization and state copies | [native-model/README.md](native-model/README.md) |

The root `reproduce_live.gd`, `reproduce_model.gd`, `reproduce_shared.gd` and original-engine programs cover the DUEL findings; their commands and result links are in the [main audit](../README.md#reproducing-the-findings). Each owner README describes its smaller focused tools and setup. Run Python probes with `-B` to keep the supplied inspection tree read-only.

EL2 inspection-runtime observations use **1.01**. Final **1.03** source was reviewed independently; a passing or failing 1.01 case is not itself a final-version verdict. Scripts which replace a specialization-roll result are explicitly conditional success/failure probes, not a test of the random-roll primitive.
