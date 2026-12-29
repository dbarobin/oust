.PHONY: help project run test release assets screenshots clean

debug = build/debug/Build/Products/Debug/Oust.app
xcodebuild = xcodebuild -project Oust.xcodeproj -scheme Oust -configuration Debug -derivedDataPath build/debug -quiet

help: ## Show this list
	@awk -F ':.*## ' '/^[a-z]+:.*## / { printf "  make %-12s %s\n", $$1, $$2 }' Makefile

project: ## Generate Oust.xcodeproj
	xcodegen generate --quiet

run: project ## Build and open a debug version
	$(xcodebuild) build
	@# A new date on the bundle tells macOS to read its icon again.
	touch $(debug)
	open -n $(debug)

test: project ## Run the tests
	$(xcodebuild) -destination "platform=macOS" test

release: ## Build the universal .dmg and .zip, with SHA-256 sums
	scripts/build.sh

assets: ## Draw the icons and make the sound again
	swift scripts/make-icons.swift
	swift scripts/make-sound.swift

screenshots: project ## Draw every window with sample data into build/snapshots
	$(xcodebuild) build
	$(debug)/Contents/MacOS/Oust --snapshots build/snapshots

clean: ## Delete the build folder and the project
	rm -rf build Oust.xcodeproj
