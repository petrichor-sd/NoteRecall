APP := .build/NoteRecall.app
FLAGS := -swift-version 5 -target $(shell uname -m)-apple-macosx14.0 -module-cache-path .build/ModuleCache

.PHONY: build run test
build: Sources/Inbox.swift Sources/main.swift Info.plist Makefile
	mkdir -p .build
	plutil -lint Info.plist
	xcrun swiftc $(FLAGS) -O Sources/Inbox.swift Sources/main.swift -o .build/NoteRecall
	@# Sign outside synced folders, where Finder may add metadata during signing.
	@set -eu; \
	stage=$$(mktemp -d); \
	trap 'rm -rf "$$stage"' EXIT; \
	app="$$stage/NoteRecall.app"; \
	mkdir -p "$$app/Contents/MacOS"; \
	cp -X Info.plist "$$app/Contents/"; \
	cp -X .build/NoteRecall "$$app/Contents/MacOS/"; \
	codesign --force --sign - "$$app"; \
	codesign --verify --strict "$$app"; \
	ditto "$$app" "$(APP)"
	codesign --verify "$(APP)"

run: build
	open "$(APP)"

test:
	mkdir -p .build
	xcrun swiftc $(FLAGS) Sources/Inbox.swift Tests/main.swift -o .build/NoteRecallTests
	.build/NoteRecallTests
