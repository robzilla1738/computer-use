# Aux Computer Use development

Read [README.md](README.md) and [CONTRIBUTING.md](CONTRIBUTING.md). Preserve existing public APIs and data formats unless a change includes a migration plan. Keep product data, local signing identities and unpublished materials out of source and logs. Use only disposable fixtures for automated tests.

Run `python3 scripts/check-source.py`, `swift test`, `swift test --package-path Rigs`, the Inspector example and `./scripts/package.sh dev` on Apple silicon. For changes to dispatch, snapshots or capture, also run the [live rigs](Rigs/README.md) and report their output. Include the macOS and Swift versions. Any ABI change also needs a C client test and an explicit compatibility decision.

Report what actually ran. Leave releases, signing and external publication to the maintainers.
