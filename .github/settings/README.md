# Repository settings

The GitHub settings this repository relies on, applied with [apply-settings.sh](../../scripts/github/apply-settings.sh). [@robzilla1738](https://github.com/robzilla1738) is the only maintainer: only he pushes to `main`, approves changes, prepares releases and tags them. Everyone else contributes through issues and pull requests.

| File | Setting |
| --- | --- |
| `repository.json` | The description and website shown on the repository page; issues are on, Projects and the wiki are off. Pull requests merge by squash or rebase, never with a merge commit, so `main` keeps the linear history its ruleset requires. Merged branches are deleted, auto-merge is off, and web commits need no sign-off. |
| `topics.json` | The topics shown on the repository page. |
| `ruleset-main.json` | The default branch takes changes only through pull requests with one approving review from a code owner ([CODEOWNERS](../CODEOWNERS)), the `macos` check of the [Computer Use workflow](../workflows/check.yml) and [source review](../workflows/source.yml) passing and a linear history. A new push dismisses earlier approvals. Nobody can force-push or delete it. Only the repository admin role bypasses these rules. |
| `ruleset-release-tags.json` | Only the admin role can create, move or delete `v*` tags. |
| `actions.json` | Workflows from forks wait for approval when the contributor is new to the repository. The default `GITHUB_TOKEN` can only read, and workflows can't approve pull requests. |

Run it once as the repository admin after creating the repository, and again after editing these files:

```sh
sh scripts/github/apply-settings.sh --repo OWNER/NAME          # print the plan
sh scripts/github/apply-settings.sh --repo OWNER/NAME --apply  # apply it
```

`python3 -IB scripts/github/test_settings.py` checks that these files are valid and match the workflows and CODEOWNERS.
