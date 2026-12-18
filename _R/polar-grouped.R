# =============================================================================
# polar-grouped.R
#
# Grouped polar summary: Temperature | Precipitation twin dials.
# Spokes Cool/Dry → Annual → Warm/Wet; separate upper and lower bars outward.
# =============================================================================

source("_R/exposure-catalogue-2026.R")

suppressPackageStartupMessages({
  library(ggplot2)
  library(dplyr)
  library(tidyr)
  library(patchwork)
  library(tibble)
})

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
        group = factor(group, levels = group)
      ) |>
      dplyr::select(group, Upper, Lower) |>
      tidyr::pivot_longer(c(Upper, Lower), names_to = "tail", values_to = "pct") |>
      dplyr::mutate(
        family = family,
        fill_key = paste(family, tail, sep = " · "),
        group_i = as.integer(group),
        x = group_i + ifelse(tail == "Upper", -0.18, 0.18)
      )
  }

  d_temp <- build_long(POLAR_TEMP_GROUPS_2026, "Temperature")
  d_precip <- build_long(POLAR_PRECIP_GROUPS_2026, "Precipitation")
  r_max <- max(30, ceiling(max(c(d_temp$pct, d_precip$pct, 25)) / 5) * 5 + 5)

  theme_p <- ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      plot.title = ggplot2::element_text(face = "bold", size = 11, hjust = 0.5),
      legend.position = "bottom",
      panel.grid.minor = ggplot2::element_blank(),
      axis.text.x = ggplot2::element_text(size = 8.5),
      axis.text.y = ggplot2::element_text(size = 7, colour = "grey40")
    )

  make_polar <- function(d, title, group_levels, fills) {
    ggplot2::ggplot(d, ggplot2::aes(x = x, y = pct, fill = fill_key)) +
      ggplot2::geom_col(width = 0.32, colour = "white", linewidth = 0.3) +
      ggplot2::geom_hline(
        yintercept = 25, linetype = "dotted",
        colour = "grey50", linewidth = 0.4
      ) +
      ggplot2::coord_polar(start = -pi / 2 - pi / 3) +
      ggplot2::scale_x_continuous(
        breaks = seq_along(group_levels),
        labels = group_levels,
        limits = c(0.5, length(group_levels) + 0.5)
      ) +
      ggplot2::scale_y_continuous(limits = c(0, r_max), breaks = c(0, 25, 50)) +
      ggplot2::scale_fill_manual(values = fills, name = NULL) +
      ggplot2::labs(title = title, x = NULL, y = "% of range exposed") +
      theme_p
  }

  p_t <- make_polar(
    d_temp, "Temperature",
    levels(d_temp$group),
    POLAR_FILL_2026[c("Temperature · Upper", "Temperature · Lower")]
  )
  p_p <- make_polar(
    d_precip, "Precipitation",
    levels(d_precip$group),
    POLAR_FILL_2026[c("Precipitation · Upper", "Precipitation · Lower")]
  )

  yr_lab <- if (length(year_range) >= 2L) {
    sprintf("%d\u2013%d", year_range[1], year_range[2])
  } else {
    as.character(year_range[1])
  }

  p_t + p_p +
    patchwork::plot_layout(nrow = 1, guides = "collect") +
    patchwork::plot_annotation(
      title = sprintf("%s", gsub("_", " ", sp_name)),
      subtitle = sprintf(
        "Grouped polar: paired upper/lower bars per climate window (max %s). Dotted = 25%% highly exposed.",
        yr_lab
      ),
      theme = ggplot2::theme(
        plot.title = ggplot2::element_text(face = "italic", size = 12),
        plot.subtitle = ggplot2::element_text(size = 8.5, colour = "grey40"),
        legend.position = "bottom"
      )
    ) &
    ggplot2::theme(legend.position = "bottom")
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
