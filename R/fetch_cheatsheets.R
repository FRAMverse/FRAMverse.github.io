# Pre-render step: pull cheatsheet PDFs from the FRAMverse/cheatsheets repo,
# make thumbnails, and write cheatsheets.yml for the listing in cheatsheets.qmd.
# Run automatically by Quarto (`pre-render` in _quarto.yml), or by hand:
#   Rscript R/fetch_cheatsheets.R
# Needs: curl, yaml, pdftools, png

`%||%` <- function(a, b) if (is.null(a)) b else a   # built into R >= 4.4

cfg       <- yaml::read_yaml("cheatsheet_sources.yml")
out_dir   <- "cheatsheets"
thumb_dir <- file.path(out_dir, "thumbs")
width_px  <- 600
dir.create(thumb_dir, showWarnings = FALSE, recursive = TRUE)

raw_url <- function(...) {
  path <- utils::URLencode(paste(..., sep = "/"))     # handles "remaining framverse"
  sprintf("https://raw.githubusercontent.com/%s/%s/%s", cfg$repo, cfg$branch, path)
}

fetch <- function(url) {
  resp <- curl::curl_fetch_memory(url)
  if (resp$status_code != 200) stop("HTTP ", resp$status_code, " for ", url, call. = FALSE)
  resp$content
}

# Read the YAML header of a cheatsheet.md (between the first two --- lines)
front_matter <- function(dir) {
  md <- tryCatch(rawToChar(fetch(raw_url(dir, "cheatsheet.md"))), error = function(e) NULL)
  if (is.null(md)) return(list())
  lines <- strsplit(md, "\r?\n")[[1]]
  fences <- which(trimws(lines) == "---")
  if (length(fences) < 2) return(list())
  tryCatch(yaml::yaml.load(paste(lines[(fences[1] + 1):(fences[2] - 1)], collapse = "\n")),
           error = function(e) list())
}

# "Updated 10/7/2026" -> "2026-10-07"
parse_updated <- function(x) {
  if (is.null(x)) return(NULL)
  d <- as.Date(sub("^\\s*Updated\\s*", "", x), format = "%m/%d/%Y")
  if (is.na(d)) NULL else format(d)
}

items <- list()
for (s in cfg$sheets) {
  pdf_path <- file.path(out_dir, paste0(s$id, ".pdf"))
  thumb    <- file.path(thumb_dir, paste0(s$id, ".png"))
  
  bytes <- tryCatch(fetch(raw_url(s$dir, s$pdf)), error = function(e) {
    warning("Cheatsheet '", s$id, "': ", conditionMessage(e), call. = FALSE); NULL
  })
  if (is.null(bytes)) {
    if (!file.exists(pdf_path)) next      # nothing to show for this one
    message("Using previously downloaded copy of ", pdf_path)
  } else {
    old <- if (file.exists(pdf_path)) readBin(pdf_path, "raw", file.size(pdf_path))
    if (!identical(old, bytes)) {
      writeBin(bytes, pdf_path)
      unlink(thumb)                        # PDF changed: rebuild its thumbnail
      message("Updated ", pdf_path)
    }
  }
  
  if (!file.exists(thumb)) {
    page_w_pt <- pdftools::pdf_pagesize(pdf_path)$width[1]   # 72 points per inch
    bmp <- pdftools::pdf_render_page(pdf_path, page = 1,
                                     dpi = width_px / (page_w_pt / 72), numeric = TRUE)
    png::writePNG(bmp, thumb)
  }
  
  fm <- front_matter(s$dir)
  item <- list(
    title       = s$title %||% fm$hero$title %||% s$id,
    description = s$description,
    path        = pdf_path,
    image       = thumb,
    categories  = as.list(s$categories),   # list so YAML writes a sequence
    date        = parse_updated(fm$updated),
    source      = sprintf("https://github.com/%s/tree/%s/%s", cfg$repo, cfg$branch,
                          utils::URLencode(s$dir))
  )
  items[[length(items) + 1]] <- Filter(Negate(is.null), item)
}

yaml::write_yaml(items, "cheatsheets.yml")
message("Wrote cheatsheets.yml (", length(items), " cheatsheets)")