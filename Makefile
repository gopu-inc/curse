GOSCRIPT_DIR ?= $(abspath ../goscript)
GD ?= $(GOSCRIPT_DIR)/build/bin/gd
CURSE_DIR ?= $(abspath .)
# The runtime measures text with the C locale functions; they need UTF-8 to see
# multibyte characters (without it "unicode cell widths" fails).
TEST_ENV = LC_ALL=C.UTF-8 GOSCRIPT_SHARE_DIR=$(GOSCRIPT_DIR)/lib

.PHONY: test test-pty golem sync

# Refreshes modules/curse, the vendored copy that `import curse` resolves to.
sync:
	cd "$(CURSE_DIR)" && rm -rf modules/curse && mkdir -p modules/curse && cp __self__.gjs README.md CHANGELOG.md Manifest.toml LICENSE main.gjs modules/curse/ && cp -r src docs examples tests modules/curse/

golem: sync
	cd "$(CURSE_DIR)" && PATH="$(GOSCRIPT_DIR)/build/bin:$$PATH" GOSCRIPT_SHARE_DIR="$(GOSCRIPT_DIR)/lib" "$(GOSCRIPT_DIR)/golem" build

test: sync
	$(TEST_ENV) $(GD) tests/foundation.gjs
	$(TEST_ENV) $(GD) tests/ui.gjs
	$(TEST_ENV) $(GD) tests/content.gjs
	cd .. && $(TEST_ENV) $(GD) curse/tests/package.gjs

# End-to-end run of the Studio app in a pseudo-terminal (needs `pip install pyte`).
test-pty: sync
	GOSCRIPT_DIR=$(GOSCRIPT_DIR) LC_ALL=C.UTF-8 python3 tests/pty_smoke.py
