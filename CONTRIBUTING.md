**English** · [Русский](docs/ru/CONTRIBUTING.md)

# Contributing to POCOjban

The repository is kept in English (primary) and Russian; bug reports and suggestions are welcome in either. Change both versions when you edit documentation.

Choose one task from the [roadmap](docs/ROADMAP.md). Describe the observed result, the exact device model and variant, the versions of the inputs used and the verification method. Distinguish observations on the phone, laboratory results and assumptions.

## What not to include

Do not attach full property dumps and logs, serial numbers, IMEI/IMSI, SIM and account identifiers, MAC addresses, keys, passwords, VPN subscriptions, NV contents, user partitions or images containing your profile. Replace local paths and usernames with clear relative labels.

Do not add firmware or proprietary blobs: use an official link and a license description. Rights to wrapper code do not automatically extend to embedded binary components.

## Before a pull request

1. Make sure the material is needed by an external reader and is understandable after a clean clone.
2. Update the appropriate document and state the limitations of the evidence.
3. Check the exact contents of the staged files and run the [publication check](docs/PUBLICATION.md).

The public contents are restricted to an explicit list. Adding a new file requires a deliberate change to `.gitignore` and the list in the publication check. Do not use forced addition to bypass this rule.
