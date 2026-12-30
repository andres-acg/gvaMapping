################################################################################
## createWithinClassSDMaps.R
##
## The between-product CV map only shows disagreement AMONG land cover products.
## This function maps the plot-level component: the within-class standard
## deviation (SD).
##
##   * One map per land cover product: every pixel receives the SD of the plot
##     values in its land cover class (weighted by sampling unit size, as the
##     class means are; wtd_sd from weightedMeanPerLandCover()). Classes sampled
##     by fewer than two plots, unsampled classes and inapplicable classes are NA.
##   * The maps are NOT combined across products, because land cover classes
##     differ among products.
##
## The class-SD rasters are built on each product's class grid and then averaged
## to the module's 250 m grid, i.e. the same operation applied to the class-mean
## rasters, so the maps are directly comparable.
##
## Outputs (output_dir): within_class_sd_<product>_250m.tif (one per product),
## within_class_sd_summary.csv
################################################################################

createWithinClassSDMaps <- function(cropped_lc_dir,
                                    weighted_mean_results,
                                    list_of_land_cover_names,
                                    inapplicable_classes_list = NULL,
                                    gva_250m_files,
                                    output_dir,
                                    target_res = 250) {

  message("\n\U0001F4D0 Mapping within-class (plot-level) SD...")
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  lc_names <- unlist(list_of_land_cover_names)

  find_file <- function(files, i, nm) {
    hit <- files[grepl(paste0("land_cover", i, "_", nm, "\\.tif$"), basename(files))]
    if (length(hit) != 1) stop("Could not find a unique raster for land_cover", i, "_", nm)
    hit
  }
  lc_files <- list.files(cropped_lc_dir, pattern = "\\.tif$", full.names = TRUE)

  wopt <- list(gdal = c("COMPRESS=DEFLATE", "TILED=YES"))
  paths <- list(); summ <- list()
  template <- NULL

  for (i in seq_along(lc_names)) {
    nm <- lc_names[[i]]

    # 250 m class-mean raster of this product: gives the grid and the mask
    mu <- terra::rast(find_file(gva_250m_files, i, nm))
    if (is.null(template)) template <- mu
    mu <- terra::resample(mu, template, method = "near")

    # class -> SD look-up (NA when the class has fewer than 2 plots)
    wm <- as.data.frame(weighted_mean_results[[i]])
    wm <- wm[!is.na(wm$land_cover_class), ]
    inap <- if (!is.null(inapplicable_classes_list) && length(inapplicable_classes_list) >= i)
      inapplicable_classes_list[[i]] else NULL
    wm <- wm[!wm$land_cover_class %in% inap, ]
    sd_class <- ifelse(is.finite(wm$wtd_sd) & wm$N >= 2, wm$wtd_sd, NA_real_)

    lc   <- terra::rast(find_file(lc_files, i, nm))
    keep <- !is.na(sd_class)   # classes without SD are left NA (others = NA)
    sd30 <- terra::classify(lc, rcl = cbind(wm$land_cover_class[keep], sd_class[keep]), others = NA)
    fact <- max(1, round(target_res / terra::res(sd30)[1]))
    sd250 <- terra::aggregate(sd30, fact = fact, fun = "mean", na.rm = TRUE)
    if (!terra::same.crs(sd250, template)) {
      sd250 <- terra::project(sd250, template, method = "bilinear")
    } else {
      sd250 <- terra::resample(sd250, template, method = "bilinear")
    }
    sd250 <- terra::mask(sd250, mu)   # only where this product maps a mean value
    names(sd250) <- nm

    paths[[nm]] <- file.path(output_dir, paste0("within_class_sd_", nm, "_250m.tif"))
    terra::writeRaster(sd250, paths[[nm]], overwrite = TRUE, wopt = wopt)

    summ[[nm]] <- data.frame(
      land_cover = nm,
      classes_mapped = nrow(wm),
      classes_without_SD_fewer_than_2_plots = sum(is.na(sd_class))
    )
  }

  utils::write.csv(do.call(rbind, summ),
                   file.path(output_dir, "within_class_sd_summary.csv"), row.names = FALSE)

  message("✅ Within-class SD rasters written to: ", output_dir)
  paths
}
