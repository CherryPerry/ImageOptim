VERSION=7.9.1
OPTIPNG_FILENAME=optipng-$(VERSION).tar.gz

build: all

all: png.h pnglibconf.h

png.h: $(OPTIPNG_FILENAME)
	tar xzf $(OPTIPNG_FILENAME) --strip-components=3 --exclude=Makefile optipng-$(VERSION)/third_party/libpng

# OptiPNG's own pnglibconf strips setjmp, text, gamma, and most transforms.
# pngcrush and guetzli call that API, so use libpng's full prebuilt config
# from the same tarball. NEON/SSE still turn on from the compiler target.
pnglibconf.h: $(OPTIPNG_FILENAME)
	tar xzf $(OPTIPNG_FILENAME) -O optipng-$(VERSION)/third_party/libpng/scripts/pnglibconf.h.prebuilt > pnglibconf.h

$(OPTIPNG_FILENAME):
	curl -L https://downloads.sourceforge.net/project/optipng/OptiPNG/optipng-$(VERSION)/$(OPTIPNG_FILENAME) -o $(OPTIPNG_FILENAME)

clean:
	rm -f $(OPTIPNG_FILENAME) pnglibconf.h

install:

.PHONY: build all install clean
