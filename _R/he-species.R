# =============================================================================
# he-species.R
#
# Paper 25% highly-exposed rule from AllCell shards:
#   max over variables of (n_distinct exposed cells / rangeSize) >= threshold
# for any year in `years` (default 2025 or 2026).
# =============================================================================

source("_R/exposure-catalogue-2026.R")
source("_R/allcell-shards.R")

suppressPackageStartupMessages({
  library(data.table)
})

# Compute HE table from one already-loaded data.table/data.frame shard.
he_from_allcell_dt <- function(dt,
                               years = HE_YEARS_DEFAULT,
                               threshold = HE_THRESHOLD_DEFAULT) {
  if (!is.data.table(dt)) setDT(dt)
  sub <- dt[year %in% as.integer(years)]
  if (!nrow(sub)) {
    return(data.table(
      spName = character(), year = integer(), group = character(),
      var = character(), n_exposed = integer(), rangeSize = integer(),
      frac = numeric()
    ))
  }
  he <- sub[, .(
    n_exposed = uniqueN(cell),
    rangeSize = rangeSize[1L],
    group = as.character(group[1L])
  ), by = .(spName, year, var)]
  he[, frac := n_exposed / rangeSize]
  he[frac >= as.numeric(threshold)]
}

# Scan all shards; write allowlist CSV + detail CSV. Returns character vector
# of HE species (union across years).
compute_he_allowlist <- function(
    data_dir = Sys.getenv("DATA_DIR", "data"),
    out_csv = file.path("config", "species-allowlist-he-2026.csv"),
    detail_csv = file.path(data_dir, "he-species-detail-2025-2026.csv"),
    years = HE_YEARS_DEFAULT,
    threshold = HE_THRESHOLD_DEFAULT
) {
  shards <- list_allcell_shards(data_dir)
  if (!length(shards)) {
    stop("[he] No AllCell shards found under ", data_dir)
  }

  parts <- list()
  for (p in shards) {
    cat(sprintf("[he] Scanning %s ...\n", basename(p)))
    t0 <- Sys.time()
    x <- readRDS(p)
    setDT(x)
    parts[[length(parts) + 1L]] <- he_from_allcell_dt(x, years = years, threshold = threshold)
    rm(x)
    gc(FALSE)
    cat(sprintf(
      "[he]   kept %s qualifying (sp × year × var) rows (%.1fs)\n",
      format(nrow(parts[[length(parts)]]), big.mark = ","),
      as.numeric(difftime(Sys.time(), t0, units = "secs"))
    ))
  }

  detail <- rbindlist(parts, use.names = TRUE, fill = TRUE)
  sp_yr <- detail[, .(max_frac = max(frac), group = group[1L]), by = .(spName, year)]
  union_sp <- sort(unique(sp_yr$spName))

  cat(sprintf(
    "[he] Years %s | threshold %.2f | union species: %s\n",
    paste(years, collapse = "|"),
    threshold,
    format(length(union_sp), big.mark = ",")
  ))
  for (yr in years) {
    cat(sprintf(
      "[he]   %d: %s species\n",
      yr,
      format(uniqueN(sp_yr[year == yr]$spName), big.mark = ",")
    ))
  }
  print(sp_yr[, .(n_species = uniqueN(spName)), by = group][order(-n_species)])

  dir.create(dirname(out_csv), recursive = TRUE, showWarnings = FALSE)
  dir.create(dirname(detail_csv), recursive = TRUE, showWarnings = FALSE)

  # Allowlist format expected by species-allowlist.R
  meta <- sp_yr[, .(
    group = group[1L],
    he_years = paste(sort(unique(year)), collapse = "|"),
    max_frac = max(max_frac)
  ), by = spName]
  setorder(meta, spName)
  allow <- data.frame(
    species = meta$spName,
    group = meta$group,
    he_years = meta$he_years,
    max_frac = meta$max_frac,
    stringsAsFactors = FALSE
  )
  utils::write.csv(allow, out_csv, row.names = FALSE)
  data.table::fwrite(detail, detail_csv)

  cat(sprintf("[he] Wrote allowlist: %s (%d species)\n", out_csv, nrow(allow)))
  cat(sprintf("[he] Wrote detail:    %s\n", detail_csv))

  invisible(union_sp)
}

# Pick a small diverse evaluation set from an HE allowlist CSV.
pick_eval_species <- function(
    allow_csv = file.path("config", "species-allowlist-he-2026.csv"),
    n = 10L,
    prefer = c("Geospiza_magnirostris", "Formicarius_rufifrons", "Pinus_alepensis"),
    seed = 2026L
) {
  allow <- utils::read.csv(allow_csv, stringsAsFactors = FALSE)
  allow$species <- gsub("[[:space:]]+", "_", trimws(allow$species))
  if (!"group" %in% names(allow)) allow$group <- "Unknown"

  set.seed(seed)
  picked <- character(0)

  # Round-robin by group first for taxonomic diversity
  groups <- split(allow$species, allow$group)
  groups <- groups[order(names(groups))]
  while (length(picked) < n && length(unlist(groups))) {
    progressed <- FALSE
    for (g in names(groups)) {
      if (length(picked) >= n) break
      pool <- setdiff(groups[[g]], picked)
      if (!length(pool)) next
      picked <- c(picked, pool[[1L]])
      groups[[g]] <- setdiff(groups[[g]], picked)
      progressed <- TRUE
    }
    if (!progressed) break
  }

  # Preferred names replace same-group picks when still HE
  for (sp in prefer) {
    if (!sp %in% allow$species || sp %in% picked) next
    if (length(picked) < n) {
      picked <- c(picked, sp)
      next
    }
    g <- allow$group[match(sp, allow$species)]
    same <- which(allow$group[match(picked, allow$species)] == g)
    if (length(same)) picked[same[[1L]]] <- sp
  }

  # Fill remainder randomly if still short
  if (length(picked) < n) {
    rest <- setdiff(allow$species, picked)
    if (length(rest)) {
      picked <- c(picked, sample(rest, min(n - length(picked), length(rest))))
    }
  }

  unique(head(picked, n))
}
