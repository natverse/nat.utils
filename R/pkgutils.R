#' Check that a suggested package is available, with install instructions
#'
#' @description \code{check_package_available} checks whether a package can be
#'   loaded and, if not, stops with a clearly formatted message telling the user
#'   how to install it. Use it to guard code paths that depend on packages
#'   listed under \code{Suggests}.
#'
#' @details The install command is chosen to match the package's source (given
#'   by \code{repo}) and the best installation tool already available in the
#'   user's library:
#'
#'   \itemize{
#'
#'   \item \strong{CRAN} (\code{repo=NULL}, the default): \code{pak} if
#'   available, otherwise \code{utils::install.packages}.
#'
#'   \item \strong{GitHub} (\code{repo} is an \code{"org/repo"} string):
#'   \code{natmanager} if available (it transparently handles GitHub remotes and
#'   authentication), otherwise \code{pak}, otherwise
#'   \code{remotes::install_github}.
#'
#'   \item \strong{Bioconductor} (\code{repo="Bioconductor"} or \code{"bioc"}):
#'   \code{pak} if available, otherwise \code{BiocManager}. If neither is
#'   installed the suggested command installs \code{BiocManager} first and a note
#'   flags that extra step.
#'
#'   \item \strong{r-universe} (\code{repo} is a universe URL such as
#'   \code{"https://natverse.r-universe.dev"}):
#'   \code{utils::install.packages} pointed at that repository.
#'
#'   }
#'
#'   If the package is installed but cannot be loaded, for example because one of
#'   its own dependencies is missing, the message says so and gives the reason.
#'
#'   When the \pkg{cli} package is available (almost always the case) the install
#'   command is shown as a clickable hyperlink in the RStudio console and other
#'   supporting terminals; otherwise a plain-text message is used.
#'
#' @param package Name of the package to check (a single string).
#' @param repo Optional install source: \code{NULL} (CRAN, the default), a
#'   GitHub \code{"org/repo"} string or URL, \code{"Bioconductor"}, or an
#'   r-universe URL (e.g. \code{"https://natverse.r-universe.dev"}). Anything else
#'   is an error. See \bold{Details}.
#' @param error Whether to raise an error when the package is missing (default
#'   \code{TRUE}). When \code{FALSE} the function returns \code{FALSE} invisibly
#'   instead, so it can be used as a plain availability test.
#' @return \code{TRUE} invisibly when the package is available, or \code{FALSE}
#'   invisibly when it is missing and \code{error=FALSE}. Otherwise an error is
#'   raised.
#' @export
#' @examples
#' \dontrun{
#' # CRAN package (the default)
#' check_package_available("arrow")
#'
#' # GitHub package: pass the "org/repo" spec as `repo`
#' check_package_available("hemibrainr", repo = "flyconnectome/hemibrainr")
#'
#' # Bioconductor package
#' check_package_available("Rgraphviz", repo = "Bioconductor")
#'
#' # r-universe: pass the universe URL as `repo`
#' check_package_available("nat.nblast", repo = "https://natverse.r-universe.dev")
#'
#' # Use as a silent availability test rather than an error
#' if (check_package_available("arrow", error = FALSE)) {
#'   # ... code that needs arrow ...
#' }
#' }
check_package_available <- function(package, repo = NULL, error = TRUE) {
  checkmate::assert_string(package, min.chars = 1)
  # so that a mistake in repo shows up even when the package is installed
  parse_repo(repo)

  # the same test as requireNamespace(), but keeping the reason for any failure
  reason <- tryCatch({
    loadNamespace(package)
    NULL
  }, error = conditionMessage)
  if (is.null(reason))
    return(invisible(TRUE))
  if (!isTRUE(error))
    return(invisible(FALSE))

  ic <- install_command(package, repo)
  # an installed package can fail to load, e.g. if a dependency is missing
  installed <- package_available(package)
  if (can_use_cli()) {
    msg <- if (installed) c(
      "The {.pkg {package}} package is installed but could not be loaded.",
      x = "{reason}",
      i = "You may need to reinstall it with {.run {ic$cmd}}"
    ) else c(
      "The {.pkg {package}} package is required but not installed.",
      i = "Install it with {.run {ic$cmd}}"
    )
    if (!is.null(ic$note))
      msg <- c(msg, i = ic$note)
    cli::cli_abort(msg, call = NULL)
  } else {
    note <- if (!is.null(ic$note)) paste0("\n  Note: ", ic$note) else ""
    if (installed)
      stop("The '", package, "' package is installed but could not be loaded.\n",
           "  Reason: ", reason, "\n",
           "  You may need to reinstall it with:  ", ic$cmd, note, call. = FALSE)
    stop("The '", package, "' package is required but not installed.\n",
         "  Install it with:  ", ic$cmd, note, call. = FALSE)
  }
}

# Build the best install command for a package given its source (`repo`).
# Returns a list with `cmd` (the command string) and optional `note` (plain
# text flagging anything the user should know, e.g. an extra prerequisite
# install). `available` is the predicate used to decide which install tool is
# present; injectable so tests can exercise each branch deterministically.
# Not exported.
# Is `pkg` installed? Used to detect which install tool (pak, natmanager, ...)
# is present. Uses packageVersion(), which reads the installed DESCRIPTION
# without loading the package namespace: we only name these tools in the install
# message, so there is no reason to load them (unlike requireNamespace()).
package_available <- function(pkg) {
  isTRUE(tryCatch({
    utils::packageVersion(pkg)
    TRUE
  }, error = function(e) FALSE))
}

install_command <- function(package, repo = NULL, available = package_available) {
  src <- parse_repo(repo)
  repo <- src$repo

  has <- available

  switch(src$type,
    github = list(cmd = if (has("natmanager"))
        sprintf('natmanager::install(pkgs = "%s")', repo)
      else if (has("pak"))
        sprintf('pak::pkg_install("%s")', repo)
      else
        sprintf('remotes::install_github("%s")', repo)),

    bioc = if (has("pak"))
        list(cmd = sprintf('pak::pkg_install("bioc::%s")', package))
      else if (has("BiocManager"))
        list(cmd = sprintf('BiocManager::install("%s")', package))
      else
        list(cmd = sprintf('install.packages("BiocManager"); BiocManager::install("%s")',
                           package),
             note = "This also installs the BiocManager package first."),

    universe = list(cmd = sprintf(
        "install.packages('%s', repos = c('%s', getOption('repos')))",
        package, repo)),

    cran = list(cmd = if (has("pak"))
        sprintf('pak::pkg_install("%s")', package)
      else
        sprintf('install.packages("%s")', package))
  )
}

#' Work out what kind of source `repo` is
#'
#' @param repo As for \code{check_package_available}
#' @return A list with \code{type} (one of cran, github, bioc or universe) and
#'   \code{repo}, in which a GitHub URL has been shortened to \code{org/repo}.
#' @noRd
parse_repo <- function(repo) {
  checkmate::assert_string(repo, null.ok = TRUE)
  if (is.null(repo) || identical(tolower(repo), "cran"))
    return(list(type = "cran", repo = repo))
  if (tolower(repo) %in% c("bioc", "bioconductor"))
    return(list(type = "bioc", repo = repo))

  github_url <- "^https?://(www[.])?github[.]com/"
  if (grepl("^https?://", repo) && !grepl(github_url, repo, ignore.case = TRUE))
    return(list(type = "universe", repo = repo))
  spec <- sub(github_url, "", repo, ignore.case = TRUE)
  # a URL can also have a trailing / or .git, or point inside the repository
  if (!identical(spec, repo)) {
    spec <- sub("([.]git)?/?$", "", spec)
    ok <- grepl("^[^/]+/[^/]+$", spec)
  } else ok <- grepl("^[^/]+/[^/]+", spec)
  if (!ok)
    stop("I don't understand repo = \"", repo, "\". Use \"CRAN\", ",
         "\"Bioconductor\", a GitHub \"org/repo\" or an r-universe URL.",
         call. = FALSE)
  list(type = "github", repo = spec)
}

#' Can we use cli to raise an error?
#'
#' \code{cli::cli_abort} needs rlang, which cli only suggests.
#' @noRd
can_use_cli <- function() {
  requireNamespace("cli", quietly = TRUE) &&
    requireNamespace("rlang", quietly = TRUE)
}
