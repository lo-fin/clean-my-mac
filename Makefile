APP_NAME := Mac Cleaner
ARTIFACT_NAME := MacCleaner
REPO := lo-fin/clean-my-mac
BUILD_DIR := build
DIST_DIR := dist

.PHONY: help app build build-dmg build-macos-local release-mac clean-build tag tag-patch tag-minor tag-major

help:
	@echo "Available commands:"
	@echo "  make app                                       - Run the app in debug mode (swift run)"
	@echo "  make build [VERSION=vX.Y.Z]                    - Build universal $(BUILD_DIR)/$(APP_NAME).app (arm64 + x86_64)"
	@echo "  make build-dmg [VERSION=vX.Y.Z]                - Build macOS DMG installer & SHA256SUMS.txt into $(DIST_DIR)/"
	@echo "  make build-macos-local [VERSION=vX.Y.Z-dev] [LOCAL_APP_NAME=\"Mac Cleaner\"] [NO_OPEN=1] - Build, install to /Applications & launch"
	@echo "  make release-mac [V=1.0.0] [DRY_RUN=1] [SKIP_BUILD=1] - Build macOS DMG locally & publish GitHub Release to $(REPO)"
	@echo "  make clean-build                               - Remove .build/, $(BUILD_DIR)/, and $(DIST_DIR)/ artifacts"
	@echo "  make tag V=1.0.0 [M=\"...\"] [DRY_RUN=1]        - Create annotated git tag & push to trigger CI/CD release"
	@echo "  make tag-patch [M=\"...\"] [DRY_RUN=1]          - Auto-bump patch version (vX.Y.Z -> vX.Y.Z+1) & push tag"
	@echo "  make tag-minor [M=\"...\"] [DRY_RUN=1]          - Auto-bump minor version (vX.Y.Z -> vX.Y+1.0) & push tag"
	@echo "  make tag-major [M=\"...\"] [DRY_RUN=1]          - Auto-bump major version (vX.Y.Z -> vX+1.0.0) & push tag"

app:
	swift run

build:
	@LATEST_TAG="$$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)"; \
	VER="$(if $(VERSION),$(VERSION),$${LATEST_TAG:-v1.0.0})"; \
	VERSION="$$VER" OUT_DIR="$(BUILD_DIR)" ./build-app.sh

build-dmg: build
	@set -e; \
	LATEST_TAG="$$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)"; \
	VER="$(if $(VERSION),$(VERSION),$${LATEST_TAG:-v1.0.0})"; \
	case "$$VER" in v*) ;; *) VER="v$$VER" ;; esac; \
	mkdir -p "$(DIST_DIR)"; \
	DMG_NAME="$(ARTIFACT_NAME)-$$VER-macos-universal.dmg"; \
	DMG_PATH="$(DIST_DIR)/$$DMG_NAME"; \
	rm -f "$$DMG_PATH"; \
	STAGE_DIR="$$(mktemp -d)"; \
	trap 'rm -rf "$$STAGE_DIR"' EXIT; \
	cp -R "$(BUILD_DIR)/$(APP_NAME).app" "$$STAGE_DIR/"; \
	ln -s /Applications "$$STAGE_DIR/Applications"; \
	hdiutil create -volname "$(APP_NAME)" -srcfolder "$$STAGE_DIR" -ov -format UDZO "$$DMG_PATH"; \
	(cd "$(DIST_DIR)" && shasum -a 256 "$$DMG_NAME" > SHA256SUMS.txt); \
	echo "✅ DMG created: $$DMG_PATH"; \
	cat "$(DIST_DIR)/SHA256SUMS.txt"

build-macos-local:
	@if [ "$$(uname -s)" != "Darwin" ]; then \
		echo "Error: build-macos-local must be run on macOS."; \
		exit 1; \
	fi
	@set -e; \
	LATEST_TAG="$$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)"; \
	DEFAULT_VER="$${LATEST_TAG:-v0.0.0}-dev"; \
	LOCAL_VER="$(if $(VERSION),$(VERSION),$$DEFAULT_VER)"; \
	VERSION="$$LOCAL_VER" OUT_DIR="$(BUILD_DIR)" ./build-app.sh; \
	LOCAL_NAME="$(if $(LOCAL_APP_NAME),$(LOCAL_APP_NAME),$(APP_NAME))"; \
	INSTALL_APP="/Applications/$$LOCAL_NAME.app"; \
	if pgrep -f "$$INSTALL_APP/Contents/MacOS/" >/dev/null 2>&1; then \
		echo "Closing running $$LOCAL_NAME..."; \
		pkill -f "$$INSTALL_APP/Contents/MacOS/" || true; \
		sleep 0.5; \
	fi; \
	echo "Installing to $$INSTALL_APP (overwriting existing)..."; \
	rm -rf "$$INSTALL_APP"; \
	ditto "$(BUILD_DIR)/$(APP_NAME).app" "$$INSTALL_APP"; \
	/usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName $$LOCAL_NAME" "$$INSTALL_APP/Contents/Info.plist" 2>/dev/null || \
		/usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string $$LOCAL_NAME" "$$INSTALL_APP/Contents/Info.plist"; \
	/usr/libexec/PlistBuddy -c "Set :CFBundleName $$LOCAL_NAME" "$$INSTALL_APP/Contents/Info.plist" 2>/dev/null || \
		/usr/libexec/PlistBuddy -c "Add :CFBundleName string $$LOCAL_NAME" "$$INSTALL_APP/Contents/Info.plist"; \
	codesign --force --deep --sign - "$$INSTALL_APP"; \
	echo "✅ Installed: $$INSTALL_APP"; \
	if [ "$(NO_OPEN)" != "1" ]; then \
		echo "Launching $$INSTALL_APP..."; \
		open "$$INSTALL_APP"; \
	fi

release-mac:
	@set -e; \
	if ! command -v gh >/dev/null 2>&1; then \
		echo "Error: GitHub CLI (gh) not found. Install with: brew install gh && gh auth login"; \
		exit 1; \
	fi; \
	RAW_TAG="$(V)"; \
	if [ -z "$$RAW_TAG" ]; then \
		RAW_TAG="$$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)"; \
	fi; \
	if [ -z "$$RAW_TAG" ]; then \
		echo "Error: No tag found. Run 'make tag-patch' first or pass V=1.0.0."; \
		exit 1; \
	fi; \
	TAG="$$RAW_TAG"; \
	case "$$TAG" in v*) ;; *) TAG="v$$TAG" ;; esac; \
	if [ "$(SKIP_BUILD)" != "1" ]; then \
		$(MAKE) --no-print-directory build-dmg VERSION="$$TAG"; \
	fi; \
	DMG_PATH="$(DIST_DIR)/$(ARTIFACT_NAME)-$$TAG-macos-universal.dmg"; \
	SUMS_PATH="$(DIST_DIR)/SHA256SUMS.txt"; \
	if [ ! -f "$$DMG_PATH" ]; then \
		echo "Error: DMG not found at $$DMG_PATH"; \
		exit 1; \
	fi; \
	PRERELEASE_FLAG=""; \
	LATEST_FLAG="--latest"; \
	case "$$TAG" in *-*) PRERELEASE_FLAG="--prerelease"; LATEST_FLAG="--latest=false" ;; esac; \
	if [ "$(DRY_RUN)" = "1" ]; then \
		echo "[DRY RUN] Would publish $$DMG_PATH and $$SUMS_PATH to $(REPO) release $$TAG"; \
		exit 0; \
	fi; \
	if gh release view "$$TAG" --repo "$(REPO)" >/dev/null 2>&1; then \
		echo "Updating existing release $$TAG on $(REPO)..."; \
		gh release upload "$$TAG" "$$DMG_PATH" "$$SUMS_PATH" --repo "$(REPO)" --clobber; \
	else \
		echo "Creating release $$TAG on $(REPO)..."; \
		gh release create "$$TAG" "$$DMG_PATH" "$$SUMS_PATH" \
			--repo "$(REPO)" \
			--title "$(APP_NAME) $$TAG" \
			--generate-notes \
			$$PRERELEASE_FLAG $$LATEST_FLAG; \
	fi; \
	echo "✅ Published: https://github.com/$(REPO)/releases/tag/$$TAG"

clean-build:
	rm -rf .build "$(BUILD_DIR)" "$(DIST_DIR)"

tag:
	@set -e; \
	if [ -z "$(V)" ]; then \
		echo "Usage: make tag V=1.0.0 [M=\"Release highlights\"] [DRY_RUN=1]"; \
		echo "Or auto-bump: make tag-patch | make tag-minor | make tag-major"; \
		exit 1; \
	fi; \
	TAG="$(V)"; \
	case "$$TAG" in v*) ;; *) TAG="v$$TAG" ;; esac; \
	if ! echo "$$TAG" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?$$'; then \
		echo "Invalid semver tag: $$TAG (expected vX.Y.Z or vX.Y.Z-beta.1)"; \
		exit 1; \
	fi; \
	if [ "$(ALLOW_DIRTY)" != "1" ] && [ -n "$$(git status --porcelain)" ]; then \
		echo "Working tree has uncommitted changes. Commit/stash first or pass ALLOW_DIRTY=1."; \
		exit 1; \
	fi; \
	if git rev-parse -q --verify "refs/tags/$$TAG" >/dev/null; then \
		echo "Tag $$TAG already exists locally."; \
		exit 1; \
	fi; \
	if git ls-remote --tags origin "refs/tags/$$TAG" | grep -q .; then \
		echo "Tag $$TAG already exists on origin."; \
		exit 1; \
	fi; \
	MSG="$(M)"; \
	if [ -z "$$MSG" ]; then MSG="Release $$TAG"; fi; \
	if [ "$(DRY_RUN)" = "1" ]; then \
		echo "[DRY RUN] Would create & push tag: $$TAG (message: $$MSG)"; \
		exit 0; \
	fi; \
	git push origin HEAD; \
	git tag -a "$$TAG" -m "$$MSG"; \
	git push origin "$$TAG"; \
	echo "✅ Pushed tag $$TAG -> CI/CD release started:"; \
	echo "   Actions: https://github.com/$(REPO)/actions"; \
	echo "   Release: https://github.com/$(REPO)/releases/tag/$$TAG"

tag-patch tag-minor tag-major:
	@set -e; \
	PART="$@"; PART="$${PART#tag-}"; \
	LATEST="$$(git tag -l 'v[0-9]*.[0-9]*.[0-9]*' --sort=-v:refname | head -n 1)"; \
	if [ -z "$$LATEST" ]; then \
		case "$$PART" in \
			major) NEXT="v1.0.0" ;; \
			minor) NEXT="v0.1.0" ;; \
			patch) NEXT="v0.1.0" ;; \
		esac; \
	else \
		BASE="$${LATEST#v}"; BASE="$${BASE%%-*}"; \
		MAJOR="$$(echo "$$BASE" | cut -d. -f1)"; \
		MINOR="$$(echo "$$BASE" | cut -d. -f2)"; \
		PATCH="$$(echo "$$BASE" | cut -d. -f3)"; \
		case "$$PART" in \
			major) NEXT="v$$((MAJOR + 1)).0.0" ;; \
			minor) NEXT="v$$MAJOR.$$((MINOR + 1)).0" ;; \
			patch) NEXT="v$$MAJOR.$$MINOR.$$((PATCH + 1))" ;; \
		esac; \
	fi; \
	echo "Latest tag: $${LATEST:-none} -> Next tag: $$NEXT"; \
	$(MAKE) --no-print-directory tag V="$$NEXT" M="$(M)" DRY_RUN="$(DRY_RUN)" ALLOW_DIRTY="$(ALLOW_DIRTY)"
