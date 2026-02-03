.PHONY: build app clean install

APP_NAME = amp-oss
BUNDLE_ID = com.opensource.amp-oss
VERSION = 1.0.0

build:
	swift build -c release

app: build
	@echo "Creating app bundle..."
	@mkdir -p $(APP_NAME).app/Contents/MacOS
	@mkdir -p $(APP_NAME).app/Contents/Resources
	@cp .build/release/$(APP_NAME) $(APP_NAME).app/Contents/MacOS/
	@cp Resources/Info.plist $(APP_NAME).app/Contents/
	@cp Resources/AppIcon.icns $(APP_NAME).app/Contents/Resources/ 2>/dev/null || true
	@echo "Created $(APP_NAME).app"

clean:
	swift package clean
	rm -rf .build
	rm -rf $(APP_NAME).app

install: app
	@echo "Installing to /Applications..."
	@cp -r $(APP_NAME).app /Applications/
	@echo "Installed $(APP_NAME).app to /Applications"

run: build
	.build/release/$(APP_NAME)
