EXTENSION    = proxy_tools
EXTVERSION   = $(shell sed -n "s/^default_version = '\(.*\)'/\1/p" proxy_tools.control)
MODULE_big   = proxy_tools
OBJS         = src/proxy_tools.o src/proxy_line.o
DATA_built   = sql/proxy_tools--$(EXTVERSION).sql
PG_CFLAGS    = -Wno-declaration-after-statement
REGRESS      = proxy_tools
REGRESS_OPTS = --inputdir=test
EXTRA_CLEAN  = build results

PG_CONFIG   ?= pg_config
PGXS        := $(shell $(PG_CONFIG) --pgxs)
include $(PGXS)

sql/proxy_tools--$(EXTVERSION).sql: sql/proxy_tools.sql
	cp $< $@

# Random lines through the parser, with memory and undefined-behaviour checks. Needs only a C compiler.
.PHONY: fuzz
fuzz:
	mkdir -p build && $(CC) -std=c99 -Wall -Wextra -Werror -g -fsanitize=address,undefined -Isrc test/fuzz.c src/proxy_line.c -o build/fuzz && ./build/fuzz
