# =============================================================================
# polar-grouped.R
#
# Grouped polar summary — ONE dial, six climate windows:
#   Cool season → Annual mean → Warm season → Dry season → Annual total → Wet season
# Separate upper and lower bars at each spoke, both outward from center.
# =============================================================================

source("_R/exposure-catalogue-2026.R")

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(tibble)
})

POLAR_GROUPS6 <- c(
  "Cool season", "Annual mean", "Warm season",
  "Dry season", "Annual total", "Wet season"
)

# polar_data: data.frame with columns var, pct_range (one row per exposure code)
build_grouped_polar_figure <- function(polar_data,
                                       sp_name,
                                       year_range = c(POLAR_YEAR_CUTOFF_2026, 2026L)) {
  pct_of <- function(code) {
    v <- polar_data$pct_range[match(code, polar_data$var)]
    if (length(v) != 1L || is.na(v)) 0 else as.numeric(v)
  }

  build_long <- function(cfg, family) {
    cfg |>
      dplyr::mutate(
        Upper = vapply(up_var, pct_of, numeric(1)),
        Lower = vapply(lo_var, pct_of, numeric(1)),
        group = as.character(group)
      ) |>
      dplyr::select(group, Upper, Lower) |>
      tidyr::pivot_longer(c(Upper, Lower), names_to = "tail", values_to = "pct") |>
      dplyr::mutate(
        family = family,
        fill_key = paste(family, tail, sep = " · ")
      )
  }

  d_all <- dplyr::bind_rows(
    build_long(POLAR_TEMP_GROUPS_2026, "Temperature"),
    build_long(POLAR_PRECIP_GROUPS_2026, "Precipitation")
  ) |>
    dplyr::mutate(
      group = factor(group, levels = POLAR_GROUPS6),
      group_i = as.integer(group),
      x = group_i + ifelse(tail == "Upper", -0.18, 0.18)
    )

  r_max <- max(30, ceiling(max(c(d_all$pct, 25)) / 5) * 5 + 5)

  yr_lab <- if (length(year_range) >= 2L) {
    sprintf("%d\u2013%d", year_range[1], year_range[2])
  } else {
    as.character(year_range[1])
  }

  # Fonts + compact canvas: Species Explorer shows the PNG ~350–450px wide, so
  # absolute theme sizes must be large and ggsave should stay near 5.5" square.
  ggplot2::ggplot(d_all, ggplot2::aes(x = x, y = pct, fill = fill_key)) +
    ggplot2::geom_col(width = 0.32, colour = "white", linewidth = 0.35) +
    ggplot2::geom_hline(
      yintercept = 25, linetype = "dotted",
      colour = "grey50", linewidth = 0.55
    ) +
    ggplot2::coord_polar(start = -pi / 2 - pi / 6, clip = "off") +
    ggplot2::scale_x_continuous(
      breaks = seq_along(POLAR_GROUPS6),
      labels = POLAR_GROUPS6,
      limits = c(0.5, length(POLAR_GROUPS6) + 0.5)
    ) +
    ggplot2::scale_y_continuous(limits = c(0, r_max), breaks = c(0, 25, 50)) +
    ggplot2::scale_fill_manual(
      values = POLAR_FILL_2026,
      breaks = names(POLAR_FILL_2026),
      labels = c("Temp upper", "Temp lower", "Precip upper", "Precip lower"),
      name = NULL,
      guide = ggplot2::guide_legend(nrow = 1, byrow = TRUE)
    ) +
    ggplot2::labs(
      title = gsub("_", " ", sp_name),
      subtitle = sprintf(
        "Six windows · paired bars (max %s) · dotted = 25%% HE",
        yr_lab
      ),
      x = NULL,
      # Drop radial title/ticks: they collide with the left spoke label on a
      # small card; the dotted ring + subtitle already mark 25% HE.
      y = NULL
    ) +
    ggplot2::theme_minimal(base_size = 18) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "italic", size = 22, hjust = 0.5),
      plot.subtitle = ggplot2::element_text(size = 13, colour = "grey35", hjust = 0.5),
      legend.position = "bottom",
      legend.text = ggplot2::element_text(size = 13),
      legend.key.size = grid::unit(1.0, "lines"),
      legend.margin = ggplot2::margin(0, 0, 0, 0),
      panel.grid.minor = ggplot2::element_blank(),
      axis.title = ggplot2::element_blank(),
      axis.text.x = ggplot2::element_text(size = 16, face = "bold", colour = "grey15"),
      axis.text.y = ggplot2::element_blank(),
      plot.margin = ggplot2::margin(14, 40, 12, 40)
    )
}

# Convenience: compute polar_data rows from allcell species rows.
# Metric = max over years (≥ cutoff) of (unique exposed cells / rangeSize * 100).
polar_data_from_allcell <- function(sp_allcell,
                                    year_cutoff = POLAR_YEAR_CUTOFF_2026) {
  vars <- EXPOSURE_VARS_2026
  if (is.null(sp_allcell) || !nrow(sp_allcell)) {
    return(tibble::tibble(var = vars, n_unique = 0L, pct_range = 0))
  }
  range_size <- sp_allcell$rangeSize[1]
  sp_recent <- dplyr::filter(sp_allcell, year >= as.integer(year_cutoff))
  by_year <- sp_recent |>
    dplyr::group_by(year, var) |>
    dplyr::summarise(n_unique = dplyr::n_distinct(cell), .groups = "drop") |>
    dplyr::mutate(pct_range = n_unique / range_size * 100) |>
    dplyr::group_by(var) |>
    dplyr::summarise(
      n_unique = max(n_unique),
      pct_range = max(pct_range),
      .groups = "drop"
    )
  tibble::tibble(var = vars) |>
    dplyr::left_join(by_year, by = "var") |>
    dplyr::mutate(
      n_unique = tidyr::replace_na(n_unique, 0L),
      pct_range = tidyr::replace_na(pct_range, 0)
    )
}
