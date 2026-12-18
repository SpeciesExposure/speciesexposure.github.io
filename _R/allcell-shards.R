# =============================================================================
# allcell-shards.R
#
# Helpers for the split 2026 AllCellExposureSpXVar_*.rds files.
# =============================================================================

source("_R/exposure-catalogue-2026.R")

list_allcell_shards <- function(data_dir = Sys.getenv("DATA_DIR", "data")) {
  paths <- file.path(data_dir, ALLCELL_SHARD_PATTERNS)
  missing <- paths[!file.exists(paths)]
  if (length(missing)) {
    warning(sprintf(
      "[allcell] Missing shard(s): %s",
      paste(basename(missing), collapse = ", ")
    ))
  }
  paths[file.exists(paths)]
}

# Legacy single-file path (pre-2026) if present
legacy_allcell_path <- function(data_dir = Sys.getenv("DATA_DIR", "data")) {
  p <- file.path(data_dir, "AllCellExposureSpXVar.rds")
  if (file.exists(p)) p else NULL
}

# Read shards and keep only requested species. Returns a data.frame (or empty).
# Streams one shard at a time to limit peak memory.
read_allcell_for_species <- function(species,
                                     data_dir = Sys.getenv("DATA_DIR", "data"),
                                     years = NULL) {
  species <- unique(as.character(species))
  if (!length(species)) {
    return(data.frame(
      cell = integer(), year = integer(), rangeSize = integer(),
      var = character(), spName = character(), group = character()
    ))
  }

  legacy <- legacy_allcell_path(data_dir)
  shards <- list_allcell_shards(data_dir)
  if (!length(shards) && is.null(legacy)) {
    stop("[allcell] No AllCellExposureSpXVar shards (or legacy file) found in ", data_dir)
  }

  parts <- list()
  paths <- c(shards, if (!is.null(legacy) && !length(shards)) legacy)
  for (p in paths) {
    cat(sprintf("[allcell] Reading %s ...\n", basename(p)))
    df <- readRDS(p)
    keep <- df$spName %in% species
    if (!is.null(years)) {
      keep <- keep & df$year %in% as.integer(years)
    }
    if (any(keep)) {
      parts[[length(parts) + 1L]] <- df[keep, , drop = FALSE]
    }
    rm(df)
    gc(FALSE)
  }

  if (!length(parts)) {
    return(data.frame(
      cell = integer(), year = integer(), rangeSize = integer(),
      var = character(), spName = character(), group = character()
    ))
  }
  out <- do.call(rbind, parts)
  rownames(out) <- NULL
  out
}

# Split allcell rows by species into a named list (for prepare-data loop).
split_allcell_by_species <- function(allcell_df) {
  if (is.null(allcell_df) || !nrow(allcell_df)) {
    return(list())
  }
  split(allcell_df, allcell_df$spName)
}
