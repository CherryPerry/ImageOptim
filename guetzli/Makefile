build: all

SUBMODULE := guetzli
STAMP := $(SUBMODULE)/guetzli/guetzli.cc

all: $(STAMP)

$(STAMP): ../.gitmodules
	../scripts/fetch-submodule guetzli && touch $@

.PHONY: build all install clean