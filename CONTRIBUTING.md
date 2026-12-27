# Contributing to Pepper Node

This repository owns the public Compose templates and operator instructions. Make node implementation changes in [Pepper source](https://github.com/friendlyventures/pepper-source/tree/main/apps/node).

For a template change, check both Compose files with the commands in [Build and contribute](README.md#build-and-contribute). Explain what happens to an existing named volume when the new template is used. Include the expected behavior for first registration, restart and upgrade when your change touches any of those paths. Keep the `preview` sidecar isolated from the network and archive. Document image recreation when changing its parser: signed in-app node updates do not replace the sidecar binary.

For a documentation change, check the commands against the current template and keep secret values, node IDs, registration links and real conversation data out of examples. Open a pull request with the behavior changed and the checks you ran. Add focused tests only when a change affects a critical behavior that the existing checks do not cover.

Report a vulnerability through [SECURITY.md](SECURITY.md) before opening a public issue. Contributions are licensed under [Apache 2.0](LICENSE).
