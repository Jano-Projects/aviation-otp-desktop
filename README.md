# Aviation OTP Observatory · Desktop

[![CI](https://github.com/Jano-Projects/aviation-otp-desktop/actions/workflows/ci.yml/badge.svg)](https://github.com/Jano-Projects/aviation-otp-desktop/actions/workflows/ci.yml)
![Lazarus](https://img.shields.io/badge/Lazarus-Free%20Pascal-2E5C9A)
![Oracle](https://img.shields.io/badge/Oracle-OCI%20(SQLdb)-F80000)
![Windows · Linux](https://img.shields.io/badge/runs%20on-Windows%20·%20Linux-555555)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

Brazil's flight punctuality in a native desktop program, written in **Free Pascal with Lazarus**. It
reads the Oracle database of [aviation-otp-observatory](https://github.com/Jano-Projects/aviation-otp-observatory)
directly (its star schema, owner `OTP`) and shows the same screens as the web application
[aviation-otp-apex](https://github.com/Jano-Projects/aviation-otp-apex), with no APEX, ORDS or web
server in between.

| Tab | What it shows |
|---|---|
| **Painel** | flights, punctuality (up to 15 minutes), cancelled and measured flights; punctuality per month; flown and cancelled flights per month |
| **Companhias** | punctuality of the 15 airlines with most flights; every airline in a sortable table, exported to CSV |
| **Aeroportos** | origin airports placed by longitude and latitude, coloured by punctuality; every origin airport in a table |
| **Horários** | punctuality per scheduled departure hour and per day of the week |

The filters at the top (first month, last month, line type) apply to every tab, as the global page
does in APEX. The interface is in Portuguese, like the APEX application.

## Running it

1. The observatory's database running with data (`python tasks.py up` and a `load` in
   aviation-otp-observatory).
2. **Oracle Instant Client** (Basic or Basic Light), the library that talks to Oracle.
3. The program from the [Releases page](https://github.com/Jano-Projects/aviation-otp-desktop/releases/latest):
   `otpdesktop-…-windows-x64.zip` or `otpdesktop-…-linux-x86_64.tar.gz`. Unzip and open `otpdesktop`.

On the first start the connection dialog asks for the password of `OTP` (`OTP_PASSWORD` in the
observatory's `.env`) and, if Instant Client is not on the system path, its folder. The step-by-step
guide, in Portuguese, is in [docs/pt/guia.md](docs/pt/guia.md).

## Building it

```bash
sudo apt install lazarus fpc libgtk2.0-dev             # Debian / Ubuntu; on Windows, install Lazarus
lazbuild otpdesktop.lpi                               # → bin/otpdesktop (bin\otpdesktop.exe)
./bin/otpdesktop --sem-conexao                        # the window, without a database
```

Or open `otpdesktop.lpi` in the Lazarus IDE and press F9.

## How it is built

```
otpdesktop.lpr        program entry: creates the main window
src/otpdata.pas       the Oracle connection (SQLdb TOracleConnection) and every query
src/otpconfig.pas     connection settings (connection.ini) and the connection dialog
src/mainform.pas      the window: filters, tabs, charts (TAChart) and tables
```

- **No form designer files.** Every window is built in code, so the whole layout can be read top
  to bottom and changed like any other code.
- **The same SQL rule as APEX.** Flights, cancelled, measurable and on-time flights are summed first and
  divided afterwards, so a percentage is right for any period (the average of monthly percentages is
  not the percentage of the period). Each query starts from one `WITH` clause holding the filters.
- **Read only.** The program never writes to the database and rolls its transaction back.
- **Oracle client loaded at run time.** `libclntsh` (Linux) or `oci.dll` (Windows) is loaded when you
  connect, from the folder in the connection dialog or the system path, with a readable message when
  it is missing.

## Project layout

```
.
├── otpdesktop.lpi / .lpr   Lazarus project and program
├── src/                    the units above
├── docs/pt/guia.md         guide in Portuguese: Instant Client, first start, building
└── .github/                CI (Linux and Windows builds, start-up check), releases, templates
```

| Document | Language | For |
|---|---|---|
| [docs/pt/guia.md](docs/pt/guia.md) | Portuguese | installing and using, step by step |
| [CHANGELOG.md](CHANGELOG.md) | English | what changed in each version |
| [CONTRIBUTING.md](CONTRIBUTING.md) | English | issues and pull requests |
| [SECURITY.md](SECURITY.md) | English | reporting vulnerabilities, where the password is kept |

## License

MIT. Data © ANAC (open data); airport data from OurAirports (public domain), both loaded by the
observatory.

## Author

**Victor Hugo dos Santos Correa**, Oracle PL/SQL developer. [LinkedIn](https://www.linkedin.com/in/victor-hsc)

Part of the Aviation OTP Observatory: the [database](https://github.com/Jano-Projects/aviation-otp-observatory),
the [web app (APEX)](https://github.com/Jano-Projects/aviation-otp-apex) and this desktop app.
