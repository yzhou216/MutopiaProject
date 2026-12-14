# Website, included by the Makefile at the root.
#
# The catalog in $(BUILD)/catalog.json joins the metadata of the pieces
# with the data files in datafiles/ and the description of each collection
# in collections/KEY/collection-info.dat.  taplo first converts the
# composers in datafiles/composers.toml to JSON for jq, and the catalog
# gives each the name that the website shows.  Haunt reads the catalog
# with site/haunt.scm and writes the pages into $(BUILD)/site, which
# replaces everything in $(DIST) but ftp/.  The other files under
# collections/KEY go beside the page of the collection, with the PDFs that
# build-aux/engrave-book.sh engraves from each LilyPond file among them.
# Pagefind then indexes the piece pages for the search page.

CATALOG := $(BUILD)/catalog.json
COMPOSERS := $(BUILD)/composers.json
COLLECTIONS := datafiles/collections.dat
SITE_SOURCES := $(shell find site -type f ! -name '*.mk')
# Description of each collection that has one, and the directories under
# collections/, whose times change when a file in them is added or removed
COLLECTION_INFO := $(wildcard collections/*/collection-info.dat)
COLLECTION_DIRS := $(shell find collections -mindepth 1 -type d)
# Files that the descriptions link to: every file under collections/KEY
# but its description and hidden files
COLLECTION_FILES := $(shell find collections -mindepth 2 -type f ! -name collection-info.dat ! -name '.*')
# Stamps of the books, the LilyPond files among them, whose PDFs go into
# $(BUILD)/books/KEY/NAME
BOOKS := $(patsubst collections/%.ly,$(BUILD)/books/%.stamp,$(filter %.ly,$(COLLECTION_FILES)))
# Version of LilyPond that engraved the books.  The file changes with it,
# so that another version engraves them again.
BOOKS_LILYPOND := $(BUILD)/books/lilypond.txt
ifneq ($(file <$(BOOKS_LILYPOND)),$(LILYPOND_VERSION))
$(shell mkdir --parents -- $(BUILD)/books)
$(file >$(BOOKS_LILYPOND),$(LILYPOND_VERSION))
endif
# Keys of the composers of the pieces, which are their first directories
PIECE_COMPOSERS := $(sort $(foreach p,$(PIECES),$(firstword $(subst /, ,$(p)))))

$(COMPOSERS): datafiles/composers.toml
	@mkdir -p -- $(@D)
	taplo get --file-path=$< --output-format=json >$@.tmp
	mv -- $@.tmp $@

# The list of metadata files goes through a file, since a recipe is one
# argument of the shell, which Linux limits to 128 KiB
$(CATALOG): $(PIECE_META) $(COMPOSERS) $(COLLECTIONS) $(COLLECTION_INFO) $(COLLECTION_DIRS) site/catalog.jq
	@mkdir -p -- $(@D)
	$(file >$@.list,$(PIECE_META))
	xargs --arg-file=$@.list cat -- | jq --slurp --sort-keys --from-file site/catalog.jq \
	  --arg lilypond '$(LILYPOND_VERSION)' --slurpfile composers $(COMPOSERS) \
	  --rawfile collections $(COLLECTIONS) \
	  $(foreach f,$(COLLECTION_INFO),--rawfile info_$(word 2,$(subst /, ,$(f))) $(f)) >$@.tmp
	mv -- $@.tmp $@
	rm -f -- $@.list

.PHONY: catalog
catalog: $(CATALOG) ## Join the metadata of the pieces into $(CATALOG)

# Keys of the composers go through a file, as the lists of check-pieces do.
# jq reads the file as one line of keys separated by spaces.
.PHONY: check-composers
check-composers: $(COMPOSERS) ## Fail if the composer of a piece has no entry in datafiles/composers.toml, listing them
	$(file >$(BUILD)/composers.list,$(PIECE_COMPOSERS))
	@jq --raw-input --raw-output --slurpfile composers $(COMPOSERS) \
	  'splits(" ") | select(length > 0 and (in($$composers[0]) | not))' \
	  $(BUILD)/composers.list >$(BUILD)/unknown-composers.txt
	@if [[ -s $(BUILD)/unknown-composers.txt ]]; then \
	  printf '%s of %s composer directories have no entry in datafiles/composers.toml:\n' \
	    "$$(wc -l <$(BUILD)/unknown-composers.txt)" '$(words $(PIECE_COMPOSERS))' >&2; \
	  cat $(BUILD)/unknown-composers.txt >&2; exit 1; \
	fi

.PHONY: summary
summary: $(CATALOG) ## Print the engraved and failed pieces as Markdown
	@jq --raw-output '"## Pieces\n\n\(.count) engraved, \(.failed | length) failed:\n", (.failed[] | "- \(.)")' $(CATALOG)

# A book is engraved again when its source, the script, or LilyPond
# changes
$(BUILD)/books/%.stamp: collections/%.ly build-aux/engrave-book.sh $(BOOKS_LILYPOND)
	@build-aux/engrave-book.sh $< $(BUILD)/books/$* $(BUILD)/books/$*.log
	@touch -- $@

.PHONY: books
books: $(BOOKS) ## Engrave the LilyPond files under collections/ into $(BUILD)/books

# Directory of the page of the collection of a file under collections/, or
# of the stamp of a book, in $(BUILD)/site
page-dir = $(BUILD)/site/collection/$(dir $(patsubst $(BUILD)/books/%,%,$(patsubst collections/%,%,$(1))))

# The home page stands for the whole site.  The files of each collection
# and the PDFs of its books go beside its page, where the relative links of
# its description lead.
$(DIST)/index.html: $(CATALOG) $(SITE_SOURCES) $(COLLECTION_FILES) $(COLLECTION_DIRS) $(BOOKS)
	rm -rf -- $(BUILD)/site
	CATALOG=$(CATALOG) OUT=$(BUILD)/site SITE_URL='$(SITE_URL)' \
	  SITE_PATH='$(SITE_PATH)' FTP_URL='$(FTP_URL)' \
	  haunt build --config=site/haunt.scm
	cp -- $(CATALOG) $(BUILD)/site/catalog.json
	$(foreach f,$(COLLECTION_FILES),mkdir --parents -- $(call page-dir,$(f)) && cp -- $(f) $(call page-dir,$(f));)
	$(foreach b,$(BOOKS),cp -- $(b:.stamp=)/*.pdf $(call page-dir,$(b));)
	mkdir -p -- $(DIST)
	find $(DIST) -mindepth 1 -maxdepth 1 ! -name ftp -exec rm -rf -- {} +
	cp -r -- $(BUILD)/site/. $(DIST)/
	pagefind --site $(DIST) --glob 'piece/**/*.html' --quiet

.PHONY: site
site: $(DIST)/index.html ## Build the website into $(DIST)

.PHONY: serve
serve: site ## Serve $(DIST) on http://localhost:8000
	python3 -m http.server --directory $(DIST) 8000
