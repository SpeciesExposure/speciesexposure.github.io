# =============================================================================
# exposure-catalogue-2026.R
#
# Single source of truth for the 2026 release variable catalogue: codes,
# labels, colours, polar spokes, and panel sources (GeoTIFF / seasonal qs).
# Source this from prepare-data, figure builders, and the dashboard build.
# =============================================================================

# All 12 exposure variable codes in the 2026 release
EXPOSURE_VARS_2026 <- c(
  "temp__12_up", "temp__12_lo",
  "precip__12_up", "precip__12_lo",
  "temp__3__warmest_up", "temp__3__warmest_lo",
  "temp__3__coldest_up", "temp__3__coldest_lo",
  "precip__3__wettest_up", "precip__3__wettest_lo",
  "precip__3__driest_up", "precip__3__driest_lo"
)

VAR_LABELS_2026 <- c(
  temp__12_up            = "Temperature: annual upper extreme",
  temp__12_lo            = "Temperature: annual lower extreme",
  precip__12_up          = "Precipitation: annual upper extreme",
  precip__12_lo          = "Precipitation: annual lower extreme",
  temp__3__warmest_up    = "Temperature: local warmest 3 mo upper",
  temp__3__warmest_lo    = "Temperature: local warmest 3 mo lower",
  temp__3__coldest_up    = "Temperature: local coldest 3 mo upper",
  temp__3__coldest_lo    = "Temperature: local coldest 3 mo lower",
  precip__3__wettest_up  = "Precipitation: local wettest 3 mo upper",
  precip__3__wettest_lo  = "Precipitation: local wettest 3 mo lower",
  precip__3__driest_up   = "Precipitation: local driest 3 mo upper",
  precip__3__driest_lo   = "Precipitation: local driest 3 mo lower"
)

VAR_COLOURS_2026 <- c(
  temp__12_up            = "#d73027",
  temp__12_lo            = "#4575b4",
  precip__12_up          = "#1a9850",
  precip__12_lo          = "#8c510a",
  temp__3__warmest_up    = "#f46d43",
  temp__3__warmest_lo    = "#a50026",
  temp__3__coldest_up    = "#fdae61",
  temp__3__coldest_lo    = "#74add1",
  precip__3__wettest_up  = "#33a02c",
  precip__3__wettest_lo  = "#006d2c",
  precip__3__driest_up   = "#a6d96a",
  precip__3__driest_lo   = "#fdcc8a"
)

# Grouped polar spokes: Cool/Dry → Annual → Warm/Wet; paired upper/lower
POLAR_TEMP_GROUPS_2026 <- tibble::tribble(
  ~group,          ~up_var,               ~lo_var,
  "Cool season",   "temp__3__coldest_up", "temp__3__coldest_lo",
  "Annual mean",   "temp__12_up",         "temp__12_lo",
  "Warm season",   "temp__3__warmest_up", "temp__3__warmest_lo"
)

POLAR_PRECIP_GROUPS_2026 <- tibble::tribble(
  ~group,          ~up_var,                 ~lo_var,
  "Dry season",    "precip__3__driest_up",  "precip__3__driest_lo",
  "Annual total",  "precip__12_up",         "precip__12_lo",
  "Wet season",    "precip__3__wettest_up", "precip__3__wettest_lo"
)

POLAR_FILL_2026 <- c(
  "Temperature · Upper"   = "#d73027",
  "Temperature · Lower"   = "#4575b4",
  "Precipitation · Upper" = "#1a9850",
  "Precipitation · Lower" = "#8c510a"
)

# Panel catalogue for Species-Explorer PNGs.
# source_type: "tif" (GeoTIFF under data/) or "qs" (wide tables under
# data/seasonal-climate-2026/). Annual precip is precip__12.qs in that release.
PANEL_CONFIG_2026 <- tibble::tribble(
  ~slug,                         ~source_type, ~source_file,            ~family,         ~label,                    ~unit,          ~offset, ~scale,  ~up_var,                 ~lo_var,                 ~color_up,  ~color_lo,
  "temperature__annual",         "tif",        "temp__12.tif",          "Temperature",   "Annual mean",             "\u00b0C",       273.15,  1,       "temp__12_up",           "temp__12_lo",           "#d73027",  "#313695",
  "temperature__local_warmest",  "qs",         "temp__3__warmest.qs",   "Temperature",   "Local warmest 3 months",  "\u00b0C",       273.15,  1,       "temp__3__warmest_up",   "temp__3__warmest_lo",   "#f46d43",  "#a50026",
  "temperature__local_coldest",  "qs",         "temp__3__coldest.qs",   "Temperature",   "Local coldest 3 months",  "\u00b0C",       273.15,  1,       "temp__3__coldest_up",   "temp__3__coldest_lo",   "#fdae61",  "#74add1",
  "precipitation__annual",       "qs",         "precip__12.qs",         "Precipitation", "Annual total",            "mm (approx)",  0,       30400,   "precip__12_up",         "precip__12_lo",         "#1a9641",  "#8c510a",
  "precipitation__local_wettest","qs",         "precip__3__wettest.qs", "Precipitation", "Local wettest 3 months",  "mm (approx)",  0,       30400,   "precip__3__wettest_up", "precip__3__wettest_lo", "#33a02c",  "#006d2c",
  "precipitation__local_driest", "qs",         "precip__3__driest.qs",  "Precipitation", "Local driest 3 months",   "mm (approx)",  0,       30400,   "precip__3__driest_up",  "precip__3__driest_lo",  "#a6d96a",  "#fdcc8a"
)

ALLCELL_SHARD_PATTERNS <- c(
  "AllCellExposureSpXVar_vertebrates.rds",
  "AllCellExposureSpXVar_plants_part01of04.rds",
  "AllCellExposureSpXVar_plants_part02of04.rds",
  "AllCellExposureSpXVar_plants_part03of04.rds",
  "AllCellExposureSpXVar_plants_part04of04.rds"
)

HE_YEARS_DEFAULT <- c(2025L, 2026L)
HE_THRESHOLD_DEFAULT <- 0.25
POLAR_YEAR_CUTOFF_2026 <- 2023L

label_var_2026 <- function(var_code) {
  lab <- VAR_LABELS_2026[as.character(var_code)]
  dplyr::if_else(is.na(lab), as.character(var_code), unname(lab))
}
