# shared setup: run scripts from this folder with R_LIBS pointing at a library
# that holds prioritizr installed from commit e128ed9f
suppressMessages({library(prioritizr); library(terra); library(sf)})
cat("prioritizr", as.character(packageVersion("prioritizr")), "\n")
