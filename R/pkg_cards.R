# Build package cards for a Quarto page from an R-universe.
# Used by packages.qmd; can also be sourced and tested on its own.

universe_packages <- function(universe = "framverse",
                              url = sprintf("https://%s.r-universe.dev/api/packages?limit=500", universe)) {
  pkgs <- jsonlite::fromJSON(url, simplifyVector = FALSE)
  
  # Pull a field from one package record, with a fallback if missing/empty
  get <- function(x, field, default = NA_character_) {
    val <- x[[field]]
    if (is.null(val) || length(val) == 0 || identical(val, "")) default else as.character(val[[1]])
  }
  
  data.frame(
    package     = vapply(pkgs, get, "", field = "Package"),
    title       = vapply(pkgs, get, "", field = "Title"),
    description = vapply(pkgs, get, "", field = "Description"),
    version     = vapply(pkgs, get, "", field = "Version"),
    pkgdown     = vapply(pkgs, get, "", field = "_pkgdown"),
    repo        = vapply(pkgs, get, "", field = "_upstream"),
    universe    = universe,
    stringsAsFactors = FALSE
  )
}

## sandbox debugging!

# Same columns as universe_packages(), but read from GitHub repos directly.
# `repos` is a vector like c("owner/repo", "owner/repo/subdir", "owner/repo@branch").
# Reads each package's DESCRIPTION from raw.githubusercontent.com (no API token
# needed). The pkgdown URL is taken from the DESCRIPTION `URL:` field: the first
# link that isn't a github.com repo link. Repos that fail are skipped with a warning.
github_packages <- function(repos) {
  one <- function(spec) {
    ref <- if (grepl("@", spec)) sub(".*@", "", spec) else "HEAD"
    parts <- strsplit(sub("@.*", "", spec), "/")[[1]]
    owner_repo <- paste(parts[1:2], collapse = "/")
    subdir <- if (length(parts) > 2) paste0(paste(parts[-(1:2)], collapse = "/"), "/") else ""
    
    raw <- sprintf("https://raw.githubusercontent.com/%s/%s/%sDESCRIPTION", owner_repo, ref, subdir)
    # Download with the curl package (the same HTTP stack jsonlite uses for
    # R-universe) rather than base url(), whose default method on Windows
    # can fail behind proxies or on some networks.
    resp <- tryCatch(curl::curl_fetch_memory(raw), error = function(e) e)
    if (inherits(resp, "error")) {
      warning("Couldn't reach GitHub for ", spec, ": ", conditionMessage(resp), call. = FALSE)
      return(NULL)
    }
    if (resp$status_code != 200) {
      warning("No DESCRIPTION for ", spec, " (HTTP ", resp$status_code, " from ", raw, ")",
              if (resp$status_code == 404) ". Check the repo name, branch, subfolder, and that the repo is public.",
              call. = FALSE)
      return(NULL)
    }
    desc <- read.dcf(textConnection(rawToChar(resp$content)))
    
    field <- function(f) if (f %in% colnames(desc)) unname(desc[1, f]) else NA_character_
    if (is.na(field("Package"))) {
      warning(spec, " has a DESCRIPTION but no Package field; skipped", call. = FALSE)
      return(NULL)
    }
    
    urls <- trimws(strsplit(field("URL"), "[,[:space:]]+")[[1]])
    urls <- urls[nzchar(urls) & !is.na(urls)]
    site <- urls[!grepl("^https?://(www\\.)?github\\.com/", urls)]
    
    data.frame(
      package     = field("Package"),
      title       = gsub("\\s+", " ", field("Title")),
      description = field("Description"),
      version     = field("Version"),
      pkgdown     = if (length(site)) site[1] else NA_character_,
      repo        = paste0("https://github.com/", owner_repo),
      universe    = NA_character_,
      stringsAsFactors = FALSE
    )
  }
  out <- do.call(rbind, lapply(repos, one))
  if (is.null(out)) {  # nothing readable: empty data frame with the same columns
    out <- data.frame(package = character(), title = character(), description = character(),
                      version = character(), pkgdown = character(), repo = character(),
                      universe = character(), stringsAsFactors = FALSE)
  }
  return(out)
}

# Trim the DESCRIPTION text to a card-sized blurb
short_desc <- function(x, n = 220) {
  x <- gsub("\\s+", " ", x)
  x <- gsub("<([^>]+)>", "\\1", x)       # <https://...> -> https://...
  ifelse(nchar(x) > n, paste0(substr(x, 1, n - 1), "\u2026"), x)
}

pkg_card <- function(p) {
  h <- htmltools::tags
  runiverse <- if (!is.na(p$universe)) sprintf("https://%s.r-universe.dev/%s", p$universe, p$package)
  home <- if (!is.na(p$pkgdown)) p$pkgdown
  else if (!is.null(runiverse)) runiverse
  else p$repo
  logo <- if (!is.na(p$pkgdown)) paste0(sub("/?$", "/", p$pkgdown), "logo.png")
  
  h$div(class = "pkg-card",
        h$div(class = "pkg-card-head",
              if (!is.null(logo)) h$img(src = logo, alt = "", class = "pkg-logo",
                                        onerror = "this.style.display='none'"),
              h$div(
                h$h3(h$a(href = home, p$package)),
                h$span(class = "pkg-version", paste0("v", p$version))
              )
        ),
        h$p(class = "pkg-title", p$title),
        h$p(class = "pkg-desc", short_desc(p$description)),
        h$div(class = "pkg-links",
              h$a(href = home, "Docs"),
              if (!is.na(p$repo)) h$a(href = p$repo, "GitHub"),
              if (!is.null(runiverse)) h$a(href = runiverse, "R-universe")
        )
  )
}

# `core` packages are shown first, in the order given; the rest alphabetically.
pkg_grid <- function(df, include = NULL, exclude = character()) {
  df <- df[!df$package %in% exclude, ]
  if(!(is.null(include))){
   df <- df[df$package %in% include, ] 
  }
  df = df[order(df$package), ]
  cards <- lapply(seq_len(nrow(df)), function(i) pkg_card(df[i, ]))
  htmltools::div(class = "pkg-grid", cards)
}