# =============================================================================
# db_00_build-he-allowlist.R
#
# Compute the 25% highly-exposed allowlist (paper single-variable rule) for
# years 2025 or 2026 from AllCell shards. Writes:
#   config/species-allowlist-he-2026.csv
#   data/he-species-detail-2025-2026.csv
#
# Usage:
#   Rscript _R/db_00_build-he-allowlist.R
# =============================================================================

.libPaths(c("/tmp/Rlib", .libPaths()))
source("_R/he-species.R")

compute_he_allowlist(
  data_dir = Sys.getenv("DATA_DIR", "data"),
  out_csv = file.path("config", "species-allowlist-he-2026.csv"),
  detail_csv = file.path(Sys.getenv("DATA_DIR", "data"), "he-species-detail-2025-2026.csv")
)
