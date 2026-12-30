datasetPreparation <- function(dataset_list, target_gva, sampling_size_m2) {

  pattern <- paste(target_gva, collapse = "|")

  # ---------------------------
  # 0. Resolve one sampling size per dataset
  # ---------------------------
  # sampling_size_m2 may arrive as a named numeric vector (as set in the global
  # scripts) or as a named list (the module's default). Flatten it, then match
  # it to the datasets BY NAME when both carry names (e.g. dataset1, dataset2,
  # ...), falling back to position otherwise -- so the order in which datasets
  # are listed can never silently pair a dataset with another one's size.
  ss <- unlist(sampling_size_m2)
  ss_names <- names(ss)
  ss <- as.numeric(ss)
  names(ss) <- ss_names
  ds_names <- names(dataset_list)
  if (is.null(ds_names)) ds_names <- paste0("dataset", seq_along(dataset_list))

  if (!is.null(names(ss)) && all(ds_names %in% names(ss))) {
    ss <- ss[ds_names]
  } else {
    if (length(ss) < length(dataset_list)) {
      stop("❌ sampling_size_m2 has ", length(ss), " value(s) but there are ",
           length(dataset_list), " dataset(s). Supply one sampling size per dataset.")
    }
    ss <- ss[seq_along(dataset_list)]
  }

  processed_list <- lapply(seq_along(dataset_list), function(X) {

    df <- dataset_list[[X]]

    # ---------------------------
    # 1. Quadrat-level filtering + aggregation
    # ---------------------------

    df$keep <- grepl(pattern, df$gva, ignore.case = TRUE)

    df <- df %>%
      dplyr::group_by(plotID, quadID) %>%
      dplyr::summarise(
        gva = "target_gva",
        measure_quad = sum(measure_quad[keep], na.rm = TRUE),
        latitude = dplyr::first(latitude),
        longitude = dplyr::first(longitude),
        sample_date = dplyr::first(sample_date),
        .groups = "drop"
      )

    df$measure_quad[is.na(df$measure_quad)] <- 0

    # ---------------------------
    # 2. Sampling size (explicit, per dataset) + source dataset label
    # ---------------------------
    # source_dataset is carried through the workflow so that results can be
    # broken down by field programme (e.g. leave-one-dataset-out validation).
    # plotID is prefixed with the dataset name so that plots from different
    # field programmes that happen to share an ID are never merged downstream
    # (several steps de-duplicate on plotID).

    df <- df %>%
      dplyr::mutate(
        plotID = paste0(ds_names[X], "_", plotID),
        sampling_size_ha = ss[[X]] / 10000,
        source_dataset = ds_names[X]
      )

    # ---------------------------
    # 3. Plot-level aggregation
    # ---------------------------

    df <- df %>%
      dplyr::group_by(plotID) %>%
      dplyr::mutate(
        measure_plot = mean(measure_quad, na.rm = TRUE)
      ) %>%
      dplyr::ungroup()

    return(as.data.frame(df))
  })

  names(processed_list) <- ds_names

  return(processed_list)
}
