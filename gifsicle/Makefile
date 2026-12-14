build: all

all: gifsicle/src/gifsicle.c

gifsicle/src/gifsicle.c: orig/src/gifsicle.c
	-rm -rf gifsicle
	cp -R orig gifsicle

orig/src/gifsicle.c: ../.gitmodules
	../scripts/fetch-submodule orig && touch orig/src/gifsicle.c

clean:
	-rm -rf gifsicle

.PHONY: build all install clean