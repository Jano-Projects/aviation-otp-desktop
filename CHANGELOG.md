# Changelog

All notable changes to this project. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

## [0.1.0] - 2026-12-15

First version: the screens of the APEX application ([aviation-otp-apex](https://github.com/Jano-Projects/aviation-otp-apex))
as a native desktop program, reading the observatory's Oracle database
([aviation-otp-observatory](https://github.com/Jano-Projects/aviation-otp-observatory)) directly.

### Added
- **Filters** at the top, as in APEX: first month, last month and line type (domestic, international,
  cargo, other). Changing a filter redraws every tab.
- **Painel**: flights, punctuality (up to 15 minutes), cancelled and measured flights; punctuality per
  month (line) and flown and cancelled flights per month (stacked bars).
- **Companhias**: punctuality of the 15 airlines with most flights (horizontal bars) and a table of every
  airline, sortable by any column and exported to CSV.
- **Aeroportos**: origin airports placed by longitude and latitude, coloured by punctuality, with the
  name on mouse-over, and a table of every origin airport (sortable, CSV).
- **Horários**: punctuality per scheduled departure hour and per day of the week.
- Connection dialog (host, port, service, user, password, Oracle Instant Client folder), saved in the
  user's configuration folder; the password only when "Lembrar a senha" is ticked.
- The same SQL rule as the APEX application: additive measures are summed first and divided afterwards,
  so percentages are right for any period.
- `--sem-conexao` opens the window without a database; `--sair-depois=N` closes it after N seconds.
- CI builds the program on Linux and Windows and opens it on a virtual screen; release tags publish the
  Linux and Windows builds.
