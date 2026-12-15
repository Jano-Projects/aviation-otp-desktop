# Security policy

## Reporting a vulnerability

Please do **not** open a public issue. Use **[Report a vulnerability](https://github.com/Jano-Projects/aviation-otp-desktop/security/advisories/new)** in the *Security* tab: the report is visible only to the maintainer.

Describe what happens, how to reproduce it and which version or commit you used. You will get an answer within a few days, and the fix will credit you if you wish.

## How the program handles secrets

- The database password is kept **only** when you tick *Lembrar a senha* in the connection dialog, in
  `connection.ini` inside your user configuration folder (`~/.config/aviation-otp-desktop` on Linux,
  `%LOCALAPPDATA%\aviation-otp-desktop` on Windows), in plain text. Untick it on shared computers.
- The program only reads: it never writes to the database, and its transaction is always rolled back.
- No credentials or personal data are part of the repository or its history.

## Supported versions

Only the latest release receives fixes.
