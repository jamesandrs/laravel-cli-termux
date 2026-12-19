# laravel-cli-termux — Termux-only build. See README.md / docs/architecture.md.
SHELL := /bin/bash

.PHONY: build package test fetch patch clean

build: ## fetch + patch + cross-compile + verify
	bash ./scripts/build.sh

package: ## .deb + pacman pkg + SHA256SUMS under dist/
	bash ./scripts/package.sh

fetch: ## clone pinned laravel/cli tree
	bash ./scripts/fetch-upstream.sh

patch: fetch ## apply Termux patch series (fail loud on drift)
	bash ./scripts/apply-patches.sh

test: ## shell unit tests (no upstream tree needed)
	bash ./tests/run.sh

clean: ## remove build/ and dist/ (keeps nothing generated)
	rm -rf build dist
