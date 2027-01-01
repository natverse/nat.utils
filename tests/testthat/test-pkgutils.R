test_that("check_package_available returns TRUE for installed packages", {
  expect_true(check_package_available("utils"))
  expect_true(check_package_available("utils", error = FALSE))
})

test_that("check_package_available errors for missing packages", {
  expect_error(check_package_available("nosuchpkg12345"),
               "required but not installed")
  expect_false(check_package_available("nosuchpkg12345", error = FALSE))
})

test_that("check_package_available gives install advice without cli or rlang", {
  local_mocked_bindings(can_use_cli = function() FALSE)
  expect_error(check_package_available("nosuchpkg12345", repo = "org/nosuchpkg12345"),
               "required but not installed.*Install it with.*org/nosuchpkg12345")
})

test_that("check_package_available needs one package name", {
  for(x in list(c("utils", "nosuchpkg12345"), character(), "", NA, NULL))
    expect_error(check_package_available(x), "Assertion on 'package' failed")
})

test_that("check_package_available explains why an installed package won't load", {
  # an installed package whose only dependency is missing
  lib <- tempfile("lib")
  src <- file.path(tempfile("src"), "brokenpkg12345")
  dir.create(lib)
  dir.create(src, recursive = TRUE)
  on.exit(unlink(c(lib, dirname(src)), recursive = TRUE))
  desc <- c("Package: brokenpkg12345", "Version: 1.0", "Title: Test",
            "Description: Test.", "License: GPL-3", "Author: A",
            "Maintainer: A <a@example.com>")
  writeLines(desc, file.path(src, "DESCRIPTION"))
  writeLines("", file.path(src, "NAMESPACE"))
  dir.create(file.path(src, "R"))
  writeLines(".onLoad <- function(...) loadNamespace('nosuchpkg12345')",
             file.path(src, "R", "onload.R"))
  utils::install.packages(src, lib = lib, repos = NULL, type = "source",
                          quiet = TRUE, INSTALL_opts = "--no-test-load")
  oldpaths <- .libPaths()
  .libPaths(c(lib, oldpaths))
  on.exit(.libPaths(oldpaths), add = TRUE)
  skip_if_not(package_available("brokenpkg12345"))

  msg <- conditionMessage(expect_error(check_package_available("brokenpkg12345")))
  expect_match(msg, "installed but could not be loaded")
  expect_match(msg, "nosuchpkg12345")
  expect_no_match(msg, "not installed")
  expect_false(check_package_available("brokenpkg12345", error = FALSE))

  local_mocked_bindings(can_use_cli = function() FALSE)
  msg <- conditionMessage(expect_error(check_package_available("brokenpkg12345")))
  expect_match(msg, "installed but could not be loaded")
  expect_match(msg, "nosuchpkg12345")
})

# helpers to force a particular set of install tools to be "available"
none <- function(p) FALSE
only <- function(...) {
  pkgs <- c(...)
  function(p) p %in% pkgs
}

test_that("install_command picks the right source", {
  # CRAN (no repo) -> pak or install.packages, always naming the package
  expect_match(install_command("arrow")$cmd, "arrow")
  expect_match(install_command("arrow", repo = "CRAN")$cmd, "arrow")

  # GitHub org/repo
  gh <- install_command("hemibrainr", repo = "flyconnectome/hemibrainr")$cmd
  expect_match(gh, "flyconnectome/hemibrainr", fixed = TRUE)
  expect_match(gh, "natmanager|pak|remotes")

  # Bioconductor
  bioc <- install_command("Rgraphviz", repo = "Bioconductor")
  expect_match(bioc$cmd, "Rgraphviz")
  expect_match(bioc$cmd, "pak|BiocManager")

  # r-universe URL
  uni <- install_command("nat.nblast", repo = "https://natverse.r-universe.dev")$cmd
  expect_match(uni, "install.packages", fixed = TRUE)
  expect_match(uni, "natverse.r-universe.dev", fixed = TRUE)
  expect_match(uni, "getOption('repos')", fixed = TRUE)
})

test_that("GitHub tool preference is natmanager > pak > remotes", {
  spec <- "flyconnectome/hemibrainr"
  expect_match(install_command("hemibrainr", spec, only("natmanager", "pak"))$cmd,
               "natmanager::install", fixed = TRUE)
  expect_match(install_command("hemibrainr", spec, only("pak"))$cmd,
               "pak::pkg_install", fixed = TRUE)
  expect_match(install_command("hemibrainr", spec, none)$cmd,
               "remotes::install_github", fixed = TRUE)
})

test_that("Bioc tool preference is pak > BiocManager, with a note when neither", {
  expect_match(install_command("Rgraphviz", "Bioconductor", only("pak", "BiocManager"))$cmd,
               "pak::pkg_install(\"bioc::Rgraphviz\")", fixed = TRUE)
  expect_match(install_command("Rgraphviz", "Bioconductor", only("BiocManager"))$cmd,
               "BiocManager::install", fixed = TRUE)
  res <- install_command("Rgraphviz", "Bioconductor", none)
  expect_match(res$cmd, "install.packages(\"BiocManager\")", fixed = TRUE)
  expect_false(is.null(res$note))
})

test_that("CRAN uses pak when available, else install.packages", {
  expect_match(install_command("arrow", available = only("pak"))$cmd,
               "pak::pkg_install(\"arrow\")", fixed = TRUE)
  expect_match(install_command("arrow", available = none)$cmd,
               "install.packages(\"arrow\")", fixed = TRUE)
})

test_that("GitHub URLs are treated like org/repo", {
  for(x in c("https://github.com/natverse/nat", "http://www.github.com/natverse/nat/",
             "https://github.com/natverse/nat.git"))
    expect_identical(install_command("nat", x, none)$cmd,
                     'remotes::install_github("natverse/nat")')
  # other ways to specify a repository are passed on as they are
  for(x in c("natverse/nat@v1.0", "org/repo/subdir", "natverse/nat#12"))
    expect_match(install_command("nat", x, none)$cmd, x, fixed = TRUE)
})

test_that("a repo that is not understood is an error", {
  for(x in c("Bio", "", "github", "natverse/", "/nat", "https://github.com/natverse",
             "https://github.com/natverse/nat/tree/master")) {
    expect_error(install_command("nat", x), "don't understand repo")
    # even if the package is installed
    expect_error(check_package_available("utils", repo = x), "don't understand repo")
  }
  expect_error(check_package_available("utils", repo = c("a/b", "c/d")),
               "Assertion on 'repo' failed")
  expect_error(check_package_available("utils", repo = NA_character_),
               "Assertion on 'repo' failed")
  expect_true(check_package_available("utils", repo = "bioc"))
})
