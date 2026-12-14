# zlib is not built here! It's included as part of libpng instead.

VERSION=7.9.1
OPTIPNG_FILENAME=optipng-$(VERSION).tar.gz

build: all

all: zlib.h zconf.h

zlib.h: $(OPTIPNG_FILENAME)
	tar xzf $(OPTIPNG_FILENAME) --strip-components=3 --exclude=Makefile optipng-$(VERSION)/third_party/zlib

# OptiPNG strips the prebuilt zconf.h. The .in file is already a usable
# unprefixed configuration.
zconf.h: zlib.h
	cp zconf.h.in zconf.h

$(OPTIPNG_FILENAME):
	curl -L https://downloads.sourceforge.net/project/optipng/OptiPNG/optipng-$(VERSION)/$(OPTIPNG_FILENAME) -o $(OPTIPNG_FILENAME)

clean:
	rm -f $(OPTIPNG_FILENAME)

install:

.PHONY: build all install clean
