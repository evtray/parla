DEVDIR := $(shell xcode-select -p)
XFRAMEWORKS := $(DEVDIR)/Library/Developer/Frameworks
XLIBS := $(DEVDIR)/Library/Developer/usr/lib
DIST := dist
XCBUILD := .build/xcode

# Solo Command Line Tools necesita ayuda para encontrar swift-testing.
TESTFLAGS := $(if $(wildcard $(XLIBS)/lib_TestingInterop.dylib), \
  -Xswiftc -F -Xswiftc $(XFRAMEWORKS) \
  -Xlinker -F -Xlinker $(XFRAMEWORKS) \
  -Xlinker -rpath -Xlinker $(XFRAMEWORKS) \
  -Xlinker -rpath -Xlinker $(XLIBS),)

.PHONY: test test-app eval-capture eval-ocr eval-live generate build run install release open clean

test:
	cd Core && swift test $(TESTFLAGS)

# Corren alojados en Parla.app: lanzan la app de verdad como anfitriona.
test-app: generate
	xcodebuild -project Parla.xcodeproj -scheme Parla -destination 'platform=macOS' test

# Manda las capturas de Core/Fixtures/capturas a la API real y cuenta cuántas
# veces acierta el caso. Necesita PARLA_API_KEY y gasta tokens: no es un test.
eval-capture:
	cd Core && swift run parla-eval Fixtures/capturas

# Sonda 1 de la lectura en vivo: lee con Vision los cuadros de diálogo de
# Core/Fixtures/en-vivo/imagenes y los compara con su .txt. No usa la API.
eval-ocr:
	cd Core && swift run parla-eval ocr Fixtures/en-vivo/imagenes

# Traduce los diálogos de Core/Fixtures/en-vivo/dialogos con Haiku 5.5 (o con
# PARLA_MODEL). Necesita PARLA_API_KEY y gasta tokens: no es un test.
eval-live:
	cd Core && swift run parla-eval live Fixtures/en-vivo/dialogos

generate:
	xcodegen generate

# Siempre regenera: si añades un archivo y no lo haces, Xcode no lo ve.
build: generate
	xcodebuild -project Parla.xcodeproj -scheme Parla -configuration Debug build

run: build
	@pkill -f 'Parla.app/Contents/MacOS/Parla' 2>/dev/null || true
	@open "$$(xcodebuild -project Parla.xcodeproj -scheme Parla -configuration Debug \
	  -showBuildSettings 2>/dev/null | awk -F' = ' '/ BUILT_PRODUCTS_DIR/{print $$2}')/Parla.app"

# Deja la app en /Applications para poder abrirla desde Spotlight. La copia de
# DerivedData se borra después: si no, Spotlight enseña dos Parla y puede abrir
# la vieja. (`make test-app` y `make run` la vuelven a crear.)
install: build
	@pkill -f 'Parla.app/Contents/MacOS/Parla' 2>/dev/null || true
	@rm -rf /Applications/Parla.app
	@app="$$(xcodebuild -project Parla.xcodeproj -scheme Parla -configuration Debug \
	  -showBuildSettings 2>/dev/null | awk -F' = ' '/ BUILT_PRODUCTS_DIR/{print $$2}')/Parla.app"; \
	  cp -R "$$app" /Applications/ && rm -rf "$$app"
	@echo "Parla instalada en /Applications. Ábrela con Spotlight (⌘Espacio → Parla)."

# Compilación Release firmada ad-hoc, empaquetada en dist/.
# Sin certificado Developer ID no se puede notarizar: en OTRO Mac, Gatekeeper
# la bloqueará y habrá que abrirla con clic derecho > Abrir la primera vez.
release: generate
	rm -rf $(DIST) $(XCBUILD)
	xcodebuild -project Parla.xcodeproj -scheme Parla -configuration Release \
	  -derivedDataPath $(XCBUILD) build
	@mkdir -p $(DIST)
	@cp -R $(XCBUILD)/Build/Products/Release/Parla.app $(DIST)/
	@codesign --force --sign - --timestamp=none $(DIST)/Parla.app
	@codesign --verify --strict --verbose=2 $(DIST)/Parla.app
	@v=$$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
	  $(DIST)/Parla.app/Contents/Info.plist); \
	  cd $(DIST) && ditto -c -k --keepParent Parla.app Parla-$$v.zip && \
	  echo "" && echo "Listo: dist/Parla-$$v.zip ($$(du -h Parla-$$v.zip | cut -f1))"

clean:
	rm -rf $(DIST) $(XCBUILD) Core/.build

open: generate
	open Parla.xcodeproj
