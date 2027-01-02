# nat.utils 0.7.0

This release addresses the NOTE in the current CRAN R-devel checks and adds
some new functions:

* replaces deprecated special argument names in `structure()` calls
* fixes the Rtools URL in README
* adds `id2char()` and `id2int64()` for converting large integer identifiers.
  These require a new import, bit64.
* adds `check_package_available()` to check for suggested packages

## Test environments
* local macOS install, R 4.6.1
* GitHub Actions: macOS, Windows and Ubuntu, R release

## R CMD check results
There were no ERRORs or WARNINGs on any platform.
