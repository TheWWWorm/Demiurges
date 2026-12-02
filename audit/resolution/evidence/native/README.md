# Native model fix verification

Run the three authored suites from the repository root with a freshly built ABI 13 library:

```text
godot --headless --path game --script res://../tools/audit_native_check.gd
godot --headless --path game --script res://../tools/audit_native_casting_check.gd
godot --headless --path game --script res://../tools/audit_native_lifecycle_check.gd
```

Each replay checks that a compiled result exists, every command was played, the limit flag is clear, and the compared live/native state agrees. Explicit capacity cases instead require the incomplete/unsupported result. The first suite also tests stale ABI rejection and named overflow diagnostics. Both installed editions are required through the project's existing profile configuration.

`checks.json` records the development verification. The lifecycle suite independently checks 89 native lines; the casting suite independently checks retained targets and payment sequencing. The root integration report records the final optimized shipping-binary reruns and full card coverage. The independent authored C representation probe and its commands are in `../native-review`.

No original executable or decompiled implementation is copied here. Historical audit evidence remains unchanged. `../../native.json` maps every accepted/deferred audit item to its native treatment and records the explicit model limits.
