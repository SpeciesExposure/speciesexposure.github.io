# =============================================================================
# db_2026_eval_10.R
#
# Evaluation build for 10 highly-exposed species:
#   1) Ensure HE allowlist exists (paper 25% rule, 2025|2026)
#   2) Pick a diverse 10-species subset (includes Cisticola_ruficeps when HE)
#   3) Run prepare-data for that subset (caches + grouped polar PNGs)
#   4) Render 2026 panel PNGs (annual temp + 4 local seasons; precip__12 deferred)
#
# Usage:
#   Rscript _R/db_2026_eval_10.R
# =============================================================================

.libPaths(c("/tmp/Rlib", .libPaths()))

suppressPackageStartupMessages({
  library(dplyr)
  library(ggplot2)
  library(patchwork)
})

data_dir <- Sys.getenv("DATA_DIR", "data")
cache_dir <- Sys.getenv("CACHE_DIR", "data")
he_csv <- file.path("config", "species-allowlist-he-2026.csv")
eval_csv <- file.path("config", "species-allowlist-eval-10.csv")
eval_n <- suppressWarnings(as.integer(Sys.getenv("EVAL_N_SPECIES", "10")))
if (is.na(eval_n) || eval_n < 1L) eval_n <- 10L

source("_R/he-species.R")
source("_R/polar-grouped.R")
source("_R/panel-figures-2026.R")

# ---- 1) HE allowlist -------------------------------------------------------
if (!file.exists(he_csv)) {
  cat("[eval-10] Building HE allowlist (this scans all AllCell shards)...\n")
  compute_he_allowlist(
    data_dir = data_dir,
    out_csv = he_csv,
    detail_csv = file.path(data_dir, "he-species-detail-2025-2026.csv")
  )
} else {
  cat(sprintf("[eval-10] Using existing HE allowlist: %s\n", he_csv))
}

# ---- 2) Pick 10 species ----------------------------------------------------
eval_species <- pick_eval_species(
  allow_csv = he_csv,
  n = eval_n,
  prefer = c("Geospiza_magnirostris", "Formicarius_rufifrons", "Pinus_alepensis"),
  seed = 2026L
)

he_meta <- utils::read.csv(he_csv, stringsAsFactors = FALSE)
he_meta$species <- gsub("[[:space:]]+", "_", trimws(he_meta$species))
eval_meta <- he_meta[match(eval_species, he_meta$species), , drop = FALSE]
utils::write.csv(eval_meta, eval_csv, row.names = FALSE)
cat(sprintf("[eval-10] Evaluation species (%d) → %s\n", length(eval_species), eval_csv))
print(eval_meta[, c("species", "group", "he_years", "max_frac")])

# ---- 3) prepare-data for the eval allowlist --------------------------------
Sys.setenv(
  SPECIES_ALLOWLIST = normalizePath(eval_csv),
  DATA_DIR = data_dir,
  CACHE_DIR = cache_dir,
  OVERWRITE_POLAR = "1"
)
# Clear DEV_N so we process all 10 allowlisted species
Sys.unsetenv("DEV_N_SPECIES")

cat("[eval-10] Running prepare-data for evaluation species...\n")
source("_R/db_01_prepare-data.R")

# ---- 4) Panel figures ------------------------------------------------------
cat("[eval-10] Building 2026 panel figures...\n")
allcell <- read_allcell_for_species(eval_species, data_dir = data_dir)
allcell_list <- split_allcell_by_species(allcell)
out_dir <- file.path(cache_dir, "species_figs")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)

for (sp in eval_species) {
  sp_rows <- allcell_list[[sp]]
  if (is.null(sp_rows) || !nrow(sp_rows)) {
    cat(sprintf("[eval-10] [skip panels] no allcell rows for %s\n", sp))
    next
  }
  range_cells <- sort(unique(sp_rows$cell))
  cat(sprintf("[eval-10] Panels for %s (%d cells)...\n", sp, length(range_cells)))
  render_species_panels_2026(
    species_name = sp,
    range_cells = range_cells,
    data_dir = data_dir,
    season_dir = file.path(data_dir, "seasonal-climate-2026"),
    out_dir = out_dir,
    overwrite = TRUE
  )
}

# ---- 5) Manifest for evaluation review -------------------------------------
figs <- list.files(out_dir, pattern = paste0("^(", paste(eval_species, collapse = "|"), ")"),
                   full.names = FALSE)
manifest <- list(
  built_at = format(Sys.time(), "%Y-%m-%d %H:%M:%S UTC", tz = "UTC"),
  species = eval_species,
  n_figures = length(figs),
  figures = figs,
  notes = c(
    "Grouped polar summary (_polar.png)",
    "Panels: temperature__annual + four local-season qs panels",
    "precip__12 annual climate panel deferred"
  )
)
manifest_path <- file.path(cache_dir, "eval-10-manifest.rds")
saveRDS(manifest, manifest_path)
utils::write.csv(
  data.frame(file = figs, stringsAsFactors = FALSE),
  file.path(cache_dir, "eval-10-figures.csv"),
  row.names = FALSE
)

cat(sprintf(
  "\n[eval-10] Done. %d species, %d figure files. Manifest: %s\n",
  length(eval_species), length(figs), manifest_path
))
