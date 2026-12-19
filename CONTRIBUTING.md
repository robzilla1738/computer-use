# Contributing to Aux Computer Use

Aux Computer Use has one maintainer, who reviews and merges every change ([governance](GOVERNANCE.md)).

1. For anything bigger than a small fix, open an issue first so the approach can be agreed. Use the bug or feature template.
2. Fork the repository, work on a branch and open a pull request against `main` using the template. Keep each pull request to one change, with a regression test where behavior changed.
3. CI runs on the pull request. A first-time contributor's runs wait for approval, and forks never receive secrets.
4. The maintainer reviews it and merges it by squash or rebase.

Before opening the pull request, run `python3 scripts/check-source.py`, `swift test`, `swift test --package-path Rigs` and `./scripts/package.sh dev` on Apple silicon, and `python3 -B scripts/source.py` (Python 3.11 or later and Gitleaks 8.30.1). For changes to dispatch, snapshots or capture, also run the [live rigs](Rigs/README.md). An ABI change also needs a C client test in `scripts/abi-v1.c`. Use invented data only.

Contributions are made under the [Apache License 2.0](LICENSE). Report security issues as [SECURITY.md](SECURITY.md) describes.
