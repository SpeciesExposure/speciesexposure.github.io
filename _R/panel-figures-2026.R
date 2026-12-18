# =============================================================================
# panel-figures-2026.R
#
# 2026 panel builders: annual temp GeoTIFF + local-season qs tables.
# Annual precip (precip__12.tif) is deferred — not in PANEL_CONFIG_2026 yet.
#
# Reuses KDE helpers from panel-figures.R.
# =============================================================================

source("_R/panel-figures.R")
source("_R/exposure-catalogue-2026.R")

suppressPackageStartupMessages({
  library(qs2)
})

# Wide seasonal qs (cell × year columns) → long (cell, year, value)
extract_qs_climate_values <- function(qs_path, range_cells, offset = 0, scale = 1) {
  if (!file.exists(qs_path)) {
    message(sprintf("  [skip] Seasonal qs not found: %s", qs_path))
    return(NULL)
  }
  tab <- qs2::qs_read(qs_path)
  idx <- match(range_cells, tab$cell)
  if (all(is.na(idx))) return(NULL)
  sub <- tab[idx, , drop = FALSE]
  year_cols <- setdiff(names(sub), "cell")
  long <- tidyr::pivot_longer(
    sub,
    cols = dplyr::all_of(year_cols),
    names_to = "year",
    values_to = "raw"
  )
  long |>
    dplyr::mutate(
      year = as.integer(year),
      value = (raw - offset) * scale,
      cell = rep(range_cells, each = length(year_cols))
    ) |>
    dplyr::filter(!is.na(value)) |>
    dplyr::select(cell, year, value)
}

extract_panel_values_2026 <- function(cfg_row, range_cells, data_dir, season_dir) {
  stopifnot(nrow(cfg_row) == 1L)
  if (identical(cfg_row$source_type, "tif")) {
    # Prefer data/<file>, then data/rast/<file>
    candidates <- c(
      file.path(data_dir, cfg_row$source_file),
      file.path(data_dir, "rast", cfg_row$source_file)
    )
    rast_path <- candidates[file.exists(candidates)][1]
    if (is.na(rast_path)) {
      message(sprintf("  [skip] Raster not found: %s", cfg_row$source_file))
      return(NULL)
    }
    r <- terra::rast(rast_path)
    layer_years <- as.integer(sub("^(WY|X)", "", names(r)))
    raw_mat <- terra::extract(r, range_cells)
    as.data.frame(raw_mat) |>
      dplyr::mutate(cell = range_cells) |>
      tidyr::pivot_longer(cols = -cell, names_to = "layer", values_to = "raw_val") |>
      dplyr::mutate(
        year = layer_years[match(layer, names(r))],
        value = raw_val - cfg_row$offset
      ) |>
      dplyr::filter(!is.na(value)) |>
      dplyr::select(cell, year, value)
  } else if (identical(cfg_row$source_type, "qs")) {
    qs_path <- file.path(season_dir, cfg_row$source_file)
    extract_qs_climate_values(
      qs_path, range_cells,
      offset = cfg_row$offset, scale = cfg_row$scale
    )
  } else {
    stop("Unknown source_type: ", cfg_row$source_type)
  }
}

# Build one panel figure from a PANEL_CONFIG_2026 row + pre-extracted vals.
# Mirrors build_single_panel_figure() but takes vals directly and always
# shows both tails when up_var/lo_var are present.
build_panel_figure_from_vals <- function(cfg_row, vals, range_cells, species_name,
                                         n_grid = N_GRID_DEFAULT,
                                         period_boundary = PERIOD_BOUNDARY_DEFAULT,
                                         n_cell_lines = N_CELL_LINES_DEFAULT) {
  if (is.null(vals) || nrow(vals) < 2) return(NULL)
  cfg <- cfg_row
  unit_label <- cfg$unit

  kde_res <- compute_var_kde_data(vals, n_grid, period_boundary)
  t_up <- if (!is.na(cfg$up_var)) compute_threshold(vals, "up", period_boundary) else NA_real_
  t_lo <- if (!is.na(cfg$lo_var)) compute_threshold(vals, "lo", period_boundary) else NA_real_
  t_up_pct <- if (!is.na(t_up)) kde_res$hist_ecdf(t_up) else NA_real_
  t_lo_pct <- if (!is.na(t_lo)) kde_res$hist_ecdf(t_lo) else NA_real_

  tiles_df <- kde_res$tiles |>
    dplyr::mutate(display_pct = rescale_pct_to_thresholds(pct_range, t_lo_pct, t_up_pct))

  thresh_rows <- list()
  if (!is.na(t_up)) {
    thresh_rows$up <- tibble::tibble(
      threshold = t_up, direction = "up", color = cfg$color_up,
      thresh_lbl = sprintf("99th (%.1f %s)", t_up, unit_label),
      text_vjust = -0.4
    )
  }
  if (!is.na(t_lo)) {
    thresh_rows$lo <- tibble::tibble(
      threshold = t_lo, direction = "lo", color = cfg$color_lo,
      thresh_lbl = sprintf("1st (%.1f %s)", t_lo, unit_label),
      text_vjust = 1.4
    )
  }
  thresh_df <- if (length(thresh_rows)) dplyr::bind_rows(thresh_rows) else NULL

  set.seed(42)
  cell_sample <- sample(range_cells, min(n_cell_lines, length(range_cells)))
  segs_df <- vals |>
    dplyr::filter(cell %in% cell_sample) |>
    dplyr::arrange(cell, year) |>
    dplyr::group_by(cell) |>
    dplyr::mutate(
      year_end = dplyr::lead(year),
      val_end = dplyr::lead(value),
      exposed_up = !is.na(t_up) & value > t_up,
      exposed_lo = !is.na(t_lo) & value < t_lo,
      exp_color = dplyr::case_when(
        exposed_up ~ cfg$color_up,
        exposed_lo ~ cfg$color_lo,
        TRUE ~ NA_character_
      )
    ) |>
    dplyr::filter(!is.na(year_end)) |>
    dplyr::ungroup()

  cdf_cols <- c("#08306b", "#08306b", "#74add1", "#ffffbf", "#fdae61", "#67000d", "#67000d")
  cdf_vals <- c(0, 0.0999, 0.1001, 0.5, 0.8999, 0.9001, 1)

  p_kde <- ggplot2::ggplot(tiles_df, ggplot2::aes(fill = display_pct)) +
    ggplot2::geom_rect(ggplot2::aes(
      xmin = year - 0.5, xmax = year + 0.5, ymin = ymin, ymax = ymax
    )) +
    ggplot2::geom_segment(
      data = dplyr::filter(segs_df, is.na(exp_color)),
      ggplot2::aes(x = year, xend = year_end, y = value, yend = val_end),
      inherit.aes = FALSE, colour = "black", alpha = 0.10, linewidth = 0.20
    ) +
    ggplot2::geom_segment(
      data = dplyr::filter(segs_df, !is.na(exp_color)),
      ggplot2::aes(
        x = year, xend = year_end, y = value, yend = val_end,
        colour = I(exp_color)
      ),
      inherit.aes = FALSE, alpha = 0.55, linewidth = 0.35
    )

  if (!is.null(thresh_df)) {
    p_kde <- p_kde +
      ggplot2::geom_hline(
        data = thresh_df,
        ggplot2::aes(yintercept = threshold, colour = I(color)),
        linetype = "dashed", linewidth = 0.55, inherit.aes = FALSE
      ) +
      ggplot2::geom_text(
        data = thresh_df,
        ggplot2::aes(x = -Inf, y = threshold, label = thresh_lbl, vjust = text_vjust),
        hjust = -0.03, size = 2.6, colour = "grey25", inherit.aes = FALSE
      )
  }

  p_kde <- p_kde +
    ggplot2::scale_fill_gradientn(
      name = "Position vs. historical thresholds",
      colours = cdf_cols, values = cdf_vals, trans = warp_legend_trans(),
      limits = c(0, 1), breaks = c(0, 0.01, 0.5, 0.99, 1),
      labels = c("Min", "1%", "Median", "99%", "Max")
    ) +
    ggplot2::guides(fill = ggplot2::guide_colorbar(
      direction = "horizontal", title.position = "top",
      barwidth = 13, barheight = 0.5,
      label.theme = ggplot2::element_text(angle = 45, hjust = 1, size = 8)
    )) +
    ggplot2::scale_x_continuous(
      name = "Year", breaks = seq(1950, 2030, by = 10), expand = c(0, 0)
    ) +
    ggplot2::scale_y_continuous(
      name = paste0("Value (", unit_label, ")"), expand = c(0, 0)
    ) +
    ggplot2::theme_minimal(base_size = 11) +
    ggplot2::theme(
      axis.text.x = ggplot2::element_text(angle = 45, hjust = 1, size = 8),
      panel.grid.major.x = ggplot2::element_line(colour = "grey88", linewidth = 0.3),
      panel.grid.major.y = ggplot2::element_blank(),
      panel.grid.minor = ggplot2::element_blank(),
      legend.position = "bottom"
    )

  hist_vals <- vals$value[vals$year <= period_boundary]
  rast_last_yr <- max(vals$year)
  recent_vals <- vals$value[vals$year == rast_last_yr]
  if (length(hist_vals) < 2 || length(recent_vals) < 2) return(p_kde)

  dh <- stats::density(hist_vals, adjust = 0.5, n = 256)
  dr <- stats::density(recent_vals, adjust = 0.5, n = 256)
  hist_lbl <- sprintf("1941\u2013%d", period_boundary)
  last_lbl <- as.character(rast_last_yr)
  dens_df <- dplyr::bind_rows(
    tibble::tibble(value = dh$x, density = dh$y / max(dh$y), period = hist_lbl),
    tibble::tibble(value = dr$x, density = dr$y / max(dr$y), period = last_lbl)
  ) |>
    dplyr::mutate(period = factor(period, levels = c(hist_lbl, last_lbl)))

  y_floor <- if (cfg$family == "Precipitation") 0 else NA_real_
  data_vals <- c(tiles_df$ymin, tiles_df$ymax, segs_df$value, thresh_df$threshold)
  data_min <- min(data_vals, na.rm = TRUE)
  data_max <- max(data_vals, na.rm = TRUE)
  if (!is.na(y_floor)) {
    y_disp_lo <- max(y_floor, data_min)
    pad <- 0.03 * (data_max - y_disp_lo)
    y_disp_hi <- data_max + pad
  } else {
    pad <- 0.03 * (data_max - data_min)
    y_disp_lo <- data_min - pad
    y_disp_hi <- data_max + pad
  }

  p_kde <- p_kde + ggplot2::coord_cartesian(ylim = c(y_disp_lo, y_disp_hi), expand = FALSE)
  period_cols <- stats::setNames(c("grey45", "#7b2d8b"), c(hist_lbl, last_lbl))

  p_dens <- ggplot2::ggplot(
    dens_df, ggplot2::aes(x = value, y = density, colour = period, fill = period)
  ) +
    ggplot2::geom_area(alpha = 0.16, position = "identity", colour = NA) +
    ggplot2::geom_line(linewidth = 0.8)

  if (!is.null(thresh_df)) {
    p_dens <- p_dens +
      ggplot2::geom_vline(
        data = thresh_df,
        ggplot2::aes(xintercept = threshold, colour = I(color)),
        linetype = "dashed", linewidth = 0.45, inherit.aes = FALSE
      )
  }

  p_dens <- p_dens +
    ggplot2::coord_flip(xlim = c(y_disp_lo, y_disp_hi), ylim = c(0, 1), expand = FALSE) +
    ggplot2::scale_colour_manual(values = period_cols, name = NULL, guide = "none") +
    ggplot2::scale_fill_manual(
      values = period_cols, name = NULL,
      guide = ggplot2::guide_legend(override.aes = list(colour = NA))
    ) +
    ggplot2::scale_x_continuous(labels = NULL, name = NULL) +
    ggplot2::scale_y_continuous(name = "Density", breaks = c(0, 0.5, 1)) +
    ggplot2::theme_minimal(base_size = 10) +
    ggplot2::theme(panel.grid = ggplot2::element_blank(), legend.position = "bottom")

  p_kde + p_dens +
    patchwork::plot_layout(widths = c(3, 2), guides = "collect") +
    patchwork::plot_annotation(
      title = sprintf(
        "%s \u2014 %s: %s",
        gsub("_", " ", species_name), cfg$family, cfg$label
      ),
      subtitle = sprintf(
        "Historical CDF 1941\u2013%d  |  Range: %d cells",
        period_boundary, length(range_cells)
      ),
      theme = ggplot2::theme(
        plot.title = ggplot2::element_text(face = "italic", size = 12),
        plot.subtitle = ggplot2::element_text(size = 8.5, colour = "grey45"),
        legend.position = "bottom",
        legend.direction = "horizontal"
      )
    )
}

render_species_panels_2026 <- function(species_name,
                                       range_cells,
                                       data_dir = Sys.getenv("DATA_DIR", "data"),
                                       season_dir = file.path(data_dir, "seasonal-climate-2026"),
                                       panel_config = PANEL_CONFIG_2026,
                                       out_dir,
                                       width = 11,
                                       height = 5.2,
                                       dpi = 140,
                                       overwrite = FALSE) {
  dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
  written <- character()

  for (i in seq_len(nrow(panel_config))) {
    cfg <- panel_config[i, ]
    out_path <- file.path(out_dir, sprintf("%s__%s.png", species_name, cfg$slug))
    if (!overwrite && file.exists(out_path)) {
      written <- c(written, out_path)
      next
    }

    vals <- extract_panel_values_2026(cfg, range_cells, data_dir, season_dir)
    fig <- tryCatch(
      build_panel_figure_from_vals(cfg, vals, range_cells, species_name),
      error = function(e) {
        message(sprintf("  [err] %s / %s: %s", species_name, cfg$slug, e$message))
        NULL
      }
    )
    if (is.null(fig)) next
    ggplot2::ggsave(out_path, fig, width = width, height = height, dpi = dpi, bg = "white")
    written <- c(written, out_path)
    cat(sprintf("  wrote %s\n", basename(out_path)))
  }
  invisible(written)
}
