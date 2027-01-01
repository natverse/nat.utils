#' Convert ids to text or 64 bit integers
#'
#' @description \code{id2char} converts ids of any kind to text. Numbers are
#'   always written out in full, so \code{1e5} becomes \code{"100000"} rather
#'   than \code{"1e+05"}.
#'
#' @details Many databases identify objects with integers that are too large for
#'   R's own \code{integer} type (2^31 or more) and sometimes too large to be
#'   stored exactly as \code{numeric} (2^53 or more). Such ids should be passed
#'   around as text or as \code{\link[bit64]{integer64}}.
#'
#'   Values that cannot be converted exactly become \code{NA} with a warning.
#'   These are: \itemize{
#'
#'   \item \code{numeric} ids of 2^53 or more, because these may already have
#'   been rounded to a different id
#'
#'   \item numbers that are not whole, such as \code{1.5}
#'
#'   \item for \code{id2int64} only, text that is not a whole number in the
#'   signed 64 bit range. This includes scientific notation such as
#'   \code{"1e5"}.
#'
#'   }
#'
#'   Missing ids, including empty text for \code{id2int64}, become \code{NA}
#'   without a warning. Factors are converted using their labels.
#'
#'   \code{id2char} returns text unchanged, so that it can be used on a mixture
#'   of ids and names or queries. Use \code{as.character(id2int64(x))} when
#'   anything that is not a valid id should become \code{NA}.
#'
#' @param x A vector of ids: \code{character}, \code{factor}, \code{integer},
#'   \code{numeric} or \code{integer64}. \code{NULL} is treated as an empty
#'   vector.
#'
#' @return For \code{id2char} a \code{character} vector and for \code{id2int64}
#'   an \code{\link[bit64]{integer64}} vector, with one element for each element
#'   of \code{x}.
#' @export
#' @examples
#' id2char(c(1, 1e5))
#' # compare with
#' as.character(c(1, 1e5))
#'
#' id2int64("720575940621039145")
#' id2char(id2int64("720575940621039145"))
#'
#' # text is unchanged by id2char
#' id2char(c("720575940621039145", "DNa02"))
id2char <- function(x) {
  if(is.character(x)) return(x)
  if(is.factor(x)) return(as.character(x))
  as.character(id2int64(x))
}

#' @description \code{id2int64} converts ids of any kind to
#'   \code{\link[bit64]{integer64}}.
#' @rdname id2char
#' @export
#' @importFrom bit64 as.integer64 is.integer64
id2int64 <- function(x) {
  if(is.integer64(x)) return(x)
  if(is.null(x)) return(bit64::integer64())
  if(is.factor(x)) x=as.character(x)
  # because class(NA)=="logical"
  if(is.logical(x) && all(is.na(x))) x=as.integer(x)

  if(is.character(x)) {
    missing_ids=is.na(x) | !nzchar(x)
    # bit64 < 4.8.0 does not accept spaces after a number
    spaced=grep("\\s", x, perl=TRUE)
    x[spaced]=gsub("^\\s+|\\s+$", "", x[spaced], perl=TRUE)
    x[!grepl("^[+-]?[0-9]+$", x, perl=TRUE)]=NA
    ids=suppressWarnings(as.integer64(x))
    # bit64 < 4.8.0 turns text that is too large into the largest integer64, so
    # check that any id with that value was really written as that number
    maxint64="9223372036854775807"
    atmax=which(ids==as.integer64(maxint64))
    written=sub("^[+]?0*", "", x[atmax], perl=TRUE)
    ids[atmax[written!=maxint64]]=bit64::NA_integer64_
  } else if(is.numeric(x)) {
    missing_ids=is.na(x)
    x[which(x!=trunc(x) | abs(x)>=2^53)]=NA
    ids=as.integer64(x)
  } else
    stop("I don't know how to handle ids of class: ",
         paste(class(x), collapse=", "))

  nbad=sum(is.na(ids) & !missing_ids)
  if(nbad>0)
    warning(nbad, " of ", length(ids), " ids could not be converted exactly ",
            "and will be NA. Use character or integer64 for large ids.")
  ids
}
