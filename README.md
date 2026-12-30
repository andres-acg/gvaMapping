# gvaMapping

A [SpaDES](https://spades.predictiveecology.org/) module that maps mean **ground vegetation attribute (GVA)** values per land cover class, from field plot data and one or more land cover products. gvaMapping is a generic tool: it isn't tied to any particular vegetation attribute, species, or region. It's meant to be straightforward to use — supply your plot data (raw or already formatted), land cover product(s), study area, and a handful of parameters, and the module does the rest (see "Inputs" and "Key parameters" below).

## Example application: caribou lichen biomass in the Southern NWT and Wek'èezhìı regions

This copy of the module was developed for a specific application: estimating mean caribou lichen (*Cladonia* spp.) biomass per land cover class, as part of a backcasting/forecasting workflow for lichen biomass and caribou habitat in the Southern NWT and Wek'èezhìı boreal caribou range planning regions, Northwest Territories, developed for Andres Caseiro Guilhem's PhD thesis (Université Laval). This produced, to our knowledge, the first predictive map of caribou lichen biomass for northwestern North America (see "Data sources & about this work" below). The resulting class-mean table is the direct input to the [`WB_LichenBiomass`](https://github.com/andres-acg/WB_LichenBiomass) module, which applies it across a full landscape raster. The defaults documented below (datasets, parameters) reflect this application — supply your own plot data, land cover product(s), study area, and parameters to apply gvaMapping to a different GVA, region, or dataset.

The manuscript's own analysis (see below) draws on four land cover products (MVI, LCC10, ABoVE, and NTEMS); this repository's example configuration and public-data defaults use two of them, LCC10 and NTEMS, both of which are downloadable without restriction. Because gvaMapping only needs a set of land cover rasters and matching parameters, it can equally be pointed at forecasted/projected land cover products to explore lichen biomass and caribou habitat under future climate and forest-change scenarios, beyond the historical products used here.

**The public example does not reproduce the values in the manuscript.** It uses one plot dataset and two land cover products, whereas the manuscript uses five datasets and four products. Its purpose is to show that the module works from start to finish with data anyone can download.

## What it does

1. Loads one or more field plot datasets (percent cover or biomass measurements of the target GVA).
2. Filters plots to the study area and, optionally, to areas undisturbed by fire.
3. Extracts the land cover class under each plot from a supplied land cover product.
4. Computes the weighted mean GVA value per land cover class (`sim$weighted_mean_results`), and evaluates the map of each land cover product with repeated calibration/validation splits (Monte Carlo cross-validation): in each of `n_folds` repetitions, a spatially balanced 70% of the plots is used to compute the class means and the remaining 30% to compute the SMAPE. A **null model** (one weighted mean for the whole study area) is scored on the same validation plots.
5. If more than one land cover product is supplied, builds an ensemble map weighted by cross-validation performance, whose SMAPE is also compared with a null model, a map of the between-product coefficient of variation (CV), which shows where the products disagree, and one **within-class standard deviation (SD) map** per product, which shows the variability among the plots of each class.

Everything expensive is cached against `gva_output_dir` — once computed for a given set of inputs, later runs (e.g. successive years of a backcasting run pointed at the same `gva_output_dir`) just reload the result.

## Quick start

This module is normally driven by a project-level script (see [`globalscript.R`](https://github.com/andres-acg/SpaDES-gvaMapping/blob/main/globalscript.R) in the `SpaDES-gvaMapping` repository), which supplies `dataset_list`, `study_area_path`, and `land_cover_paths` via `setupProject()`. Standalone:

```r
library(SpaDES.core)

simInitAndSpades(
  times = list(start = 2020, end = 2020),
  modules = "gvaMapping",
  paths = list(modulePath = ".."),
  params = list(gvaMapping = list(gva_output_dir = "outputs/gvaMapping"))
)
```

With no other inputs supplied, the run above works out of the box — see **Running with no inputs** below.

## Running with no inputs (public-data-only defaults)

As of 2026-08-11, `gvaMapping` no longer requires any private data to run. If `study_area_path`, `land_cover_paths`, or `dataset_list` are left unsupplied, `Init()` auto-fetches a public default for each:

| Input | Default if unsupplied | Source |
|---|---|---|
| `study_area_path` | Southern NWT and Wek'èezhìı boreal caribou range planning regions boundary | Zenodo, [doi:10.5281/zenodo.20492584](https://doi.org/10.5281/zenodo.20492584) |
| `land_cover_paths` | LCC10 and NTEMS land cover, `land_cover_year` (default 2010) | [LCC10 (2010 Land Cover of Canada)](https://open.canada.ca/data/en/dataset/4e615eae-b90c-420b-adee-2ca35896caf6) and [NTEMS (VLCE2)](https://opendata.nfis.org/mapserver/nfis-change_eng.html), both Government of Canada open data, fetched via `loadLandCovers()` |
| `dataset_list` | Dataset1 (Deninu Kųę́ First Nation et al. 2026) only | Zenodo, [doi:10.5281/zenodo.20054559](https://doi.org/10.5281/zenodo.20054559) |

**What this deliberately does *not* do**: datasets 2–5 (Baltzer et al., Errington et al., NFI ground plots, Cook et al.) are not downloaded automatically and are never substituted with placeholder values. The Baltzer et al. (2021) data can be obtained from [Dryad](https://doi.org/10.5061/dryad.t1g1jwt15); see the Data availability statement of the manuscript for the others. If they're not supplied, the class-mean table is computed from dataset1 alone — a real result from real (if more limited) public data, not a synthetic stand-in. Supply your own `dataset_list` (see `SpaDES-gvaMapping/globalscript.R`'s `raw_dataset1`/`dataset_list` block) to include them.

No plot data are stored in this repository.

## Inputs

| Object | Class | Description | Required? |
|---|---|---|---|
| `dataset_list` | `list` | Named list (`dataset1`, `dataset2`, ...) of formatted plot datasets, as data frames or paths/URLs to them | No — auto-fetches dataset1 only if unsupplied |
| `study_area_path` | `character` | Path or URL to the study area shapefile used to filter plots | No — auto-fetches the Southern NWT and Wek'èezhìı boundary if unsupplied |
| `land_cover_paths` | `list` | Named list of paths/URLs to the land cover product(s) | No — auto-fetches LCC10 and NTEMS if unsupplied |
| `disturbances_path` | `character` | Path or URL to a disturbance (fire) polygon layer, used to screen out disturbed plots | Optional — omitted entirely if not supplied |

## Key parameters

Defaults below (set 2026-08-11) match the LCC10 + NTEMS + Deninu Kųę́ public-data-only configuration, so the module has sensible values even with zero parameters supplied.

| Parameter | Default | Description |
|---|---|---|
| `measure_class` | `"intensive"` | Whether plot values are already per-unit-area (`"intensive"`) or need area correction (`"extensive"`) |
| `measure_name` / `unit` | `"Biomass"` / `"kg ha⁻¹"` | Labels for outputs and plots |
| `sampling_size_m2` | `list(dataset1 = 0.25)` | Plot sampling area per dataset, in m² |
| `target_gva` | Cladonia spp. synonym/code list | Which GVA values to filter and pool from the raw plot data |
| `list_of_land_cover_names` | `list(land_cover1 = "LCC10", land_cover2 = "NTEMS")` | Name(s) of the land cover product(s) supplied |
| `land_cover_year` | `2010` | Reference year for the land cover products |
| `inapplicable_classes_list` | `list(land_cover1 = c(17, 18), land_cover2 = c(20, 31))` | Land cover classes excluded from mapping per product (e.g. water, urban, snow/ice) |
| `water_classes_list` | `list(land_cover1 = 18, land_cover2 = 20)` | Water class(es) per product, for visualization/area accounting |
| `abbrev_list` | LCC10 and NTEMS legends | Class code → label lookup per product for plots |
| `run_cross_validation` | `TRUE` | Set `FALSE` to skip the cross-validation when only the class-mean table is needed |
| `calibration_fraction` | `0.7` | Share of plots used for calibration in each repetition ; the rest (30 % by default) are used to compute the SMAPE |
| `n_folds` | `10` | Number of repetitions of the accuracy assessment. Set to `1` for quick runs such as back-casting |
| `ensemble_min_weight` | `0.10` | Minimum relative inverse-squared-SMAPE weight for a product to enter the ensemble |
| `ensemble_exclude` | `NA` | Product name(s) to leave out of the ensemble (e.g. `"LCC10"`) |
| `compute_within_class_sd` | `TRUE` | Write one within-class SD map per product (when more than one product is supplied) |
| `gva_output_dir` | `<outputPath>/gvaMapping` | Where outputs are written/cached; point several runs at the same folder to compute once and reuse |
| `seed` | `81` | Reproducibility seed for cross-validation/sampling |

## Outputs

| Object | Class | Description |
|---|---|---|
| `weighted_mean_results` | `data.frame` | The class-mean GVA table per land cover product — the key output consumed by `WB_LichenBiomass` |
| `dataset_list` | `list` | Plot datasets after study-area (and disturbance) filtering |
| `gva_map` | `SpatRaster` | GVA map per land cover product (written to `gva_output_dir`, not kept as an in-memory object) |
| `bar_plot` / `pie_chart` | `ggplot` | Class-mean bar plot and class-proportion pie chart per land cover product |
| `ensemble_gva_map` / `cv_map` | `SpatRaster` | Ensemble map and between-product coefficient-of-variation map, when more than one land cover product is supplied |
| `within_class_sd_paths` | `list` | Paths to the within-class SD rasters, one per product (`within_class_sd/`) |

Raster and plot outputs are written to `gva_output_dir` rather than kept as `simList` objects — see that folder after a run.

### Accuracy results

Written to `cross_validation_results/` inside `gva_output_dir`:

- **`original_cv_summary.csv`** — the map of each land cover product. Class means are computed from the calibration plots, and the SMAPE of the map and of its null model from the validation plots. Values are means over the repetitions.
- **`ensemble_smape_averaged.csv`** — the ensemble map, produced only when more than one land cover product is supplied. The ensemble map uses all the available plots. Its SMAPE describes how closely the map agrees with the plot data, averaged over `n_folds` spatially balanced samples of the plots (30% by default). Its null model is the weighted mean of all plots.
- `smape_per_fold.csv`, `smape_null_per_fold.csv`, `ensemble_smape_per_fold.csv` — the values of each repetition.

A SMAPE lower than that of the null model means that the land cover classes improve the prediction.

Outputs are reused if they already exist in `gva_output_dir`. When inputs or parameters change, point `gva_output_dir` to a new folder or delete the old one.

## Related modules

- [`WB_LichenBiomass`](https://github.com/andres-acg/WB_LichenBiomass) — consumes `weighted_mean_results` and applies it across the full landscape raster.
- [`WB_VegBasedDrainage`](https://github.com/andres-acg/WB_VegBasedDrainage), [`WB_NonForestedVegClasses`](https://github.com/andres-acg/WB_NonForestedVegClasses) — other modules in the same backcasting workflow.

## Data sources & about this work

`gvaMapping` is part of a manuscript currently under review at a scientific journal:

> Guilhem, A.C., Barros, C., Degré-Timmons, G.É., Greuel, R.J., Errington, R.C., Baltzer, J.L., McIntire, E.J.B., Johnstone, J.F., & Cumming, S.G. *gvaMapping: a SpaDES module for mapping ground vegetation attributes from plot data and land cover products.*

See also [`citation.bib`](citation.bib).

Data sources for the example application above:

- Deninu Kųę́ First Nation et al. (2026). *Lichen plot data*. Zenodo. [doi:10.5281/zenodo.20054559](https://doi.org/10.5281/zenodo.20054559)
- Southern NWT and Wek'èezhìı boreal caribou range planning regions boundary. Zenodo. [doi:10.5281/zenodo.20492584](https://doi.org/10.5281/zenodo.20492584)
- Latifovic, R. et al. (2017). *Land Cover of Canada 2010 (LCC10)*. Natural Resources Canada / Government of Canada Open Data.
- Hermosilla, T. et al. (2022). *NTEMS (National Terrestrial Ecosystem Monitoring System) land cover, VLCE2*. Government of Canada Open Data.

## Author

Andres Caseiro Guilhem (andres.caseiro-guilhem.1@ulaval.ca), Université Laval.
