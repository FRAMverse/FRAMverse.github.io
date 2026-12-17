# Adding packages

`packages.qmd` auto-populates packages from the `r-universe` and github repsitories, using the functions in `R/pkg-cards`. If a new package is added to the R universe, by default it will be added to the "Additional FRAMverse" section. To shift it to `key_packages` or "Auxilary packages", update the `key_packages` or `auxillary_packages` vectors defined in the first code chunk.

For packages on github but not in the R universe (presumably in the "Auxilary packages" or "See Also" section), it will be necessary to add them to the `github_packages` call in that section.

# Adding cheatsheets

fetch_cheatsheets.R fetches cheatsheets from the cheatsheet repo, saves a local copy to `/cheatsheets/`, and renders a thumbnail image.

How it works now

1.  cheatsheet-sources.yml (in the site repo) is the only list you maintain. For each sheet it gives an id, the folder and PDF name in the cheatsheets repo, a description and a category. The two current sheets are already filled in; add more as we add more cheatsheets.
2.  Before each build, R/fetch_cheatsheets.R does the following:
    - Downloads each PDF to cheatsheets/<id>.pdf.
    - Makes a thumbnail of page 1, but only when the PDF has changed since the last build.
    - Reads the YAML header of each cheatsheet.md, taking the title from hero: title: and the card's date from updated: "Updated 10/7/2026".
    - Writes cheatsheets.yml, which the listing page then displays.

The cheatsheets here **are the versions we link to from all other packages**.

# Adding news:

Each blog post should have its own folder in `posts/`; the blog post should be `index.qmd`. Images for that post should also live in that folder. Render each new post locally with `quarto render posts/<folder>/index.qmd` or `quarto preview`. Then commit `_freeze/` folder and the post. 