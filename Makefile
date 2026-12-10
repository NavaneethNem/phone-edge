# SPDX-License-Identifier: Apache-2.0
PKG_CONFIG ?= pkg-config
PYTHON ?= python3
CFLAGS ?= -O2

bridge_dir := vendor/deskflow-bridge
bridge_libs := libusb-1.0 openssl libsystemd
bridge_sources := $(addprefix $(bridge_dir)/,aoa_hid.c bridge.c clipboard.c deskflow_client.c keymap.c)
bridge_headers := $(wildcard $(bridge_dir)/*.h)
classic := build/phone-edge-classic

.PHONY: all check clean
all: $(classic)

$(classic): src/phone-edge-classic.c $(bridge_sources) $(bridge_headers)
	mkdir -p $(@D)
	$(CC) $(CPPFLAGS) $(CFLAGS) -std=gnu11 -Wall -Wextra -I$(bridge_dir) \
		$$($(PKG_CONFIG) --cflags $(bridge_libs)) src/phone-edge-classic.c $(bridge_sources) \
		$(LDFLAGS) -o $@ $$($(PKG_CONFIG) --libs $(bridge_libs)) -lm $(LDLIBS)

check: $(classic)
	$(PYTHON) -B tests/test_hid_target.py
	@status=0; $(classic) ignored.pem ignored.pem ignored 65536 phone 100 100 >/dev/null 2>&1 || status=$$?; test "$$status" -eq 2

clean:
	$(RM) $(classic)
