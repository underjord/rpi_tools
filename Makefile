# Makefile for compiling rpi_tools NIF

# Detect the operating system
UNAME_S := $(shell uname -s)

# Set the C compiler
CC ?= gcc

# Erlang/Elixir include paths
ERL_INCLUDE_DIR ?= $(shell erl -eval 'io:format("~s", [lists:concat([code:root_dir(), "/erts-", erlang:system_info(version), "/include"])])' -s init stop -noshell)
ERL_INTERFACE_DIR ?= $(shell erl -eval 'io:format("~s", [code:lib_dir(erl_interface)])' -s init stop -noshell)

# Compiler flags
CFLAGS = -O3 -std=c99 -fPIC -Wall -Wextra -Wno-unused-parameter
CFLAGS += -I$(ERL_INCLUDE_DIR)

# Linker flags
LDFLAGS = -shared

# Platform-specific settings
ifeq ($(UNAME_S),Linux)
    LDFLAGS += -fPIC
endif

ifeq ($(UNAME_S),Darwin)
    LDFLAGS += -dynamiclib -undefined dynamic_lookup
endif

# Source and output files
C_SRC_DIR = c_src
PRIV_DIR = priv
C_SRC_FILES = $(wildcard $(C_SRC_DIR)/*.c)
NIF_SO = $(PRIV_DIR)/rpi_tools_io.so

# Default target
all: $(PRIV_DIR) $(NIF_SO)

# Create priv directory if it doesn't exist
$(PRIV_DIR):
	mkdir -p $(PRIV_DIR)

# Compile the NIF
$(NIF_SO): $(C_SRC_FILES)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $^

# Clean build artifacts
clean:
	rm -f $(NIF_SO)
	rm -rf $(PRIV_DIR)

.PHONY: all clean
