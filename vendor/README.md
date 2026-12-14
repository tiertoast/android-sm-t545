# Private vendor files

[V] Follow [the vendor recipe](../docs/vendor-sources.md) in the OrbStack VM.
The population script stages 100 files from stock firmware, upstream inputs
and local builds. Transfer the resulting archive privately to WSL2 as described
in [Build flow](../docs/current-state.md#build-flow-windows-pc-wsl2-ubuntu).
Never commit the staged tree, firmware or keys.
