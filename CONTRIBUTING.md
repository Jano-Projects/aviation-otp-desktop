# Contributing

Thanks for your interest in the Aviation OTP Observatory desktop app. Issues and pull requests are welcome, in English or Portuguese.

## Issues

Open an issue with one of the templates:

- **Bug report**: something fails or gives a wrong result. Include what you did, the message you saw and your environment (OS, Lazarus version if you built it, Oracle Instant Client version, database version from `select banner_full from v$version`).
- **Feature request**: an idea, starting from the problem it solves.

Never paste passwords, `connection.ini` files or personal data. Security problems go through the [security policy](SECURITY.md), not public issues.

## Pull requests

1. Fork the repository and create a branch from `main`.
2. Keep each pull request focused on one change, and update the documentation and `CHANGELOG.md` (under *Unreleased*) when behaviour changes.
3. Make sure the CI checks pass (**Build · Linux** and **Build · Windows**). A pull request can only be merged with them green.
4. Pull requests are merged with *squash* (one commit per pull request) and the branch is deleted afterwards: the repository keeps only `main`.

Commit messages follow a short prefix (`feat:`, `fix:`, `docs:`, `chore:`, `CI:`) and an imperative summary.

By participating you agree to follow the [code of conduct](CODE_OF_CONDUCT.md).
