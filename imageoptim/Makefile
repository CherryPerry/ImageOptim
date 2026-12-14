HELPINDEXES=$(addsuffix Help.helpindex, $(wildcard *.lproj/Help/))
SUBMODULES=../svgcleaner/src

build: all

all: $(SUBMODULES) pngout helpindexes

$(SUBMODULES): ../.gitmodules
	../scripts/fetch-submodule $(shell dirname $@) && touch $@

PNGOUT_ZIP = pngout-20230322-mac.zip
PNGOUT_URL = https://jonof.id.au/files/kenutils/$(PNGOUT_ZIP)

# Proprietary binary; not redistributable in git.
pngout:
	@if [ -s pngout ] && [ -x pngout ]; then \
		exit 0; \
	fi
	@rm -f pngout $(PNGOUT_ZIP)
	@if command -v wget >/dev/null; then \
		wget -q -O $(PNGOUT_ZIP) $(PNGOUT_URL); \
	else \
		curl -Lf -o $(PNGOUT_ZIP) $(PNGOUT_URL); \
	fi
	@unzip -p $(PNGOUT_ZIP) pngout-20230322-mac/pngout > pngout.tmp
	@rm -f $(PNGOUT_ZIP)
	@test -s pngout.tmp
	@mv pngout.tmp pngout
	@chmod a+rx pngout
	@codesign -s - --force ./pngout

clean:
	-rm -rf pngout pngout.tmp pngout-20230322-mac.zip

install:

helpindexes:: $(HELPINDEXES)

%/Help.helpindex: %/index.html %/prefs.html
	./makehelp.sh $(patsubst %.lproj/Help/Help.helpindex,%,$@)

.PHONY: build all install clean
