bigid <- "720575940621039145"
maxint64 <- "9223372036854775807"

test_that("id2char writes numbers out in full", {
  expect_identical(id2char(c(1, 100)), c("1", "100"))
  expect_identical(id2char(c(1e5, 3e9, 1e15, 1e15+1)),
                   c("100000", "3000000000", "1000000000000000",
                     "1000000000000001"))
  expect_identical(id2char(100000L), "100000")
  expect_identical(id2char(bit64::as.integer64(bigid)), bigid)
  op <- options(scipen = -5)
  on.exit(options(op))
  expect_identical(id2char(c(1, 1e5)), c("1", "100000"))
})

test_that("id2char returns text unchanged", {
  x <- c(a=bigid, b="DNa02", c="1e5", d=" 123 ", e="", f=NA)
  expect_identical(id2char(x), x)
})

test_that("id2int64 is exact", {
  expect_s3_class(id2int64(bigid), "integer64")
  expect_identical(as.character(id2int64(c(bigid, maxint64, "0", "-5"))),
                   c(bigid, maxint64, "0", "-5"))
  expect_identical(as.character(id2int64(c(1e5, 2^53-1))),
                   c("100000", "9007199254740991"))
  expect_identical(as.character(id2int64(5L)), "5")
  expect_silent(ids <- id2int64(c(" 123 ", "456\n", "\t-7")))
  expect_identical(as.character(ids), c("123", "456", "-7"))
  i64 <- bit64::as.integer64(c(bigid, NA))
  expect_identical(id2int64(i64), i64)
})

test_that("factors are converted using their labels", {
  f <- factor(c("456", "123", NA))
  expect_identical(id2char(f), c("456", "123", NA))
  expect_identical(as.character(id2int64(f)), c("456", "123", NA))
})

test_that("missing and empty ids are handled quietly", {
  for(x in list(NA, NA_integer_, NA_real_, NaN, NA_character_,
                bit64::NA_integer64_)) {
    expect_silent(ids <- id2int64(x))
    expect_s3_class(ids, "integer64")
    expect_true(is.na(ids))
    expect_silent(chids <- id2char(x))
    expect_identical(chids, NA_character_)
  }
  expect_silent(ids <- id2int64(c("", "123")))
  expect_identical(as.character(ids), c(NA, "123"))

  for(x in list(NULL, character(), numeric(), integer(), logical(),
                factor(), bit64::integer64())) {
    expect_identical(id2int64(x), bit64::integer64())
    expect_identical(id2char(x), character())
  }
})

test_that("ids that cannot be converted exactly become NA with a warning", {
  for(x in list(c(1, 2^53), c(1, 1.5), c(1, Inf))) {
    expect_warning(ids <- id2int64(x), "1 of 2 ids")
    expect_identical(as.character(ids), c("1", NA))
    expect_warning(chids <- id2char(x), "1 of 2 ids")
    expect_identical(chids, c("1", NA))
  }
  # includes one more than the largest int64 and the largest uint64
  for(bad in c("DNa02", "1e5", "1.5", "12 13", "9223372036854775808",
               "18446744073709551615")) {
    expect_warning(ids <- id2int64(c("1", NA, bad)), "1 of 3 ids")
    expect_identical(as.character(ids), c("1", NA, NA))
  }
})

test_that("ids that are too large are NA whatever the version of bit64", {
  # bit64 < 4.8.0 turns these into the largest integer64
  toobig <- c("9223372036854775808", "92233720368547758070",
              "19223372036854775807", "+9223372036854775808",
              " 99999999999999999999 ")
  expect_warning(ids <- id2int64(toobig), "5 of 5 ids")
  expect_true(all(is.na(ids)))
  # other ways to write the largest integer64
  ok <- c(maxint64, paste0("+", maxint64), paste0("00", maxint64),
          paste0(" ", maxint64))
  expect_silent(ids <- id2int64(ok))
  expect_identical(as.character(ids), rep(maxint64, 4))

  # as above, but with the old behaviour of bit64
  local_mocked_bindings(as.integer64 = function(x, ...) {
    if(is.character(x))
      x[grepl("[1-9][0-9]{19}|922337203685477580[89]", x)] <- maxint64
    bit64::as.integer64(x, ...)
  })
  expect_warning(ids <- id2int64(toobig), "5 of 5 ids")
  expect_true(all(is.na(ids)))
  expect_silent(ids <- id2int64(ok))
  expect_identical(as.character(ids), rep(maxint64, 4))
})

test_that("other classes are an error", {
  for(x in list(TRUE, list("123"), data.frame(id="123"), Sys.Date())) {
    expect_error(id2int64(x), "ids of class")
    expect_error(id2char(x), "ids of class")
  }
})
