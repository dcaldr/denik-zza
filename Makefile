ifeq ($(OS),Windows_NT)
    SHELL := cmd.exe
    DART := dart
    MKDIR = if not exist "$(subst /,\,$1)" mkdir "$(subst /,\,$1)"
    RM = if exist "$(subst /,\,$1)" del /F /Q "$(subst /,\,$1)"
    TOUCH = type nul >> "$1"
    TOUCH_NOW = echo.>> "$1"
    HAS_ISCC := $(shell where iscc 2>nul)
    ifeq ($(strip $(HAS_ISCC)),)
        HAS_ISCC := $(shell if exist "%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe" echo "%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe")
    endif
    ifeq ($(strip $(HAS_ISCC)),)
        HAS_ISCC := $(shell if exist "%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe" echo "%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe")
    endif
    ifeq ($(strip $(HAS_ISCC)),)
        HAS_ISCC := $(shell if exist "%ProgramFiles%\Inno Setup 6\ISCC.exe" echo "%ProgramFiles%\Inno Setup 6\ISCC.exe")
    endif
    HAS_WSL := $(shell where wsl 2>nul)

else
    SHELL := /bin/bash
    DART := dart
    MKDIR = mkdir -p "$1"
    RM = rm -f "$1"
    TOUCH = touch "$1"
    TOUCH_NOW = touch "$1"
    HAS_ISCC :=
    HAS_WSL :=
endif

# Stav a složky
STATE_DIR := build/.make_state
DIST_DIR := dist

# Zdrojové soubory (Make hlídá jejich změny)
LIB_SOURCES := $(wildcard lib/*.dart lib/**/*.dart)
TEST_SOURCES := $(wildcard test/*.dart test/**/*.dart)

# Verbose mód (výchozí: tichý bez zbytečných logů, VERBOSE=1 pro plný výpis)
VERBOSE ?= 0
ifeq ($(VERBOSE),1)
    TEST_REPORTER := compact
else
    TEST_REPORTER := failures-only
endif

# Zákaz paralelního běhu (make -j): chrání sdílené .dart_tool/, Gradle build/app/ a interaktivní prompt hesla pro MSIX
.NOTPARALLEL:

.PHONY: help check check-available check-keys clean release release-available release-test manifest icons \
        bench-e2e-windows bench-e2e-android bench-e2e-linux \
        windows-all windows-inno windows-msix windows-zip \
        android-all android-apk android-aab web linux-wsl linux-all

help:
	@echo Denik ZZA - Make Release System
	@echo   make check              - Staticka analyza + Drift + testy (inkrementalni)
	@echo   make check VERBOSE=1    - Plny vystup testu
	@echo   make check-available    - Overi kody a vypise stav vsech dostupnych toolchainu
	@echo   make check-keys         - Overi platnost podpisovych klicu a hesel (MSIX + Android)
	@echo   make icons              - Vygeneruje ikony pro vsechny platformy (vcetne multi-res Windows ICO)
	@echo   make release            - Sestavi vsechny lokalne dostupne platformy + manifest
	@echo   make release-test       - Testovaci pruchod celeho releasu bez hesel (TEST_ONLY_*)
	@echo   make manifest           - Pouze prepocita SHA-256 a vygeneruje manifest z dist/
	@echo   make bench-e2e-windows  - E2E Canary benchmark na Windows
	@echo   make bench-e2e-android  - E2E Canary benchmark na Android zarizeni / emulatoru
	@echo   make bench-e2e-linux    - E2E Canary benchmark na Linuxu
	@echo   make windows-all        - Vsechny Windows vystupy + size analyza
	@echo   make android-all        - APK + Google Play App Bundle (AAB) + size analyza
	@echo   make android-apk        - Sideload APK
	@echo   make android-aab        - Google Play App Bundle (AAB) + size analyza
	@echo   make web                - Web SPA release archiv
	@echo   make linux-wsl          - Linux balicek pres WSL (pokud je dostupne)
	@echo   make clean              - Vymaze zkompilovane vystupy i checkpointy

# Generování aplikačních ikon ze SVG: přegeneruje se jen při změně vstupů (make -B icons vynutí)
ICON_SOURCES := assets/icon_creation/form_bandage_icon_proper_size_full.svg flutter_launcher_icons.yaml $(wildcard tool/*icon*.dart)
ICON_STAMP := $(STATE_DIR)/icons.stamp

$(ICON_STAMP): $(ICON_SOURCES)
	@$(call MKDIR,$(STATE_DIR))
	@echo === Generování ikon ===
	@$(DART) run tool/export_icons.dart
	@$(DART) run flutter_launcher_icons
	@$(DART) run tool/generate_web_icons.dart
	@$(DART) run tool/generate_linux_icons.dart
	@$(DART) run tool/check_icon_masks.dart
	@$(call TOUCH_NOW,$@)

windows/runner/resources/app_icon.ico: $(ICON_STAMP)
	@$(DART) run tool/generate_windows_icon.dart

icons: $(ICON_STAMP) windows/runner/resources/app_icon.ico

# 1. Quality Gates (Fail-Fast, ani tuk na analyzu, drift integrace)
$(STATE_DIR)/quality_gates.stamp: $(LIB_SOURCES) $(TEST_SOURCES) pubspec.yaml
	@$(call MKDIR,$(STATE_DIR))
	@$(call MKDIR,$(DIST_DIR))
	@echo === [1/5] Quality Gates ===
	@$(DART) run tool/release.dart version-check
	flutter analyze --fatal-infos --fatal-warnings
	flutter test --no-pub test/drift_generated/schema_verification_test.dart
	flutter test --no-pub -r $(TEST_REPORTER) --fail-fast
	@$(call TOUCH,$@)
	@echo [OK] Quality gates prosly ciste.

check: $(STATE_DIR)/quality_gates.stamp

# Rychlá inspekce dostupných cílových formátů a stavu toolchainů
check-available:
	@$(DART) run tool/release.dart check-available

# Kontrola existence a platnosti hesel podpisových klíčů (MSIX + Android)
check-keys:
	@$(DART) run tool/release.dart check-keys



# 2. E2E Canary Benchmarks (Jursky Park Performance)
$(STATE_DIR)/e2e_canary_windows.stamp: $(STATE_DIR)/quality_gates.stamp
	@echo === [2/5] E2E Canary Benchmark (Windows) ===
	@$(DART) run tool/release.dart bench-e2e windows
	@$(call TOUCH,$@)

bench-e2e-windows: $(STATE_DIR)/e2e_canary_windows.stamp

bench-e2e-android: $(STATE_DIR)/quality_gates.stamp
	@echo === E2E Canary Benchmark (Android) ===
	@$(DART) run tool/release.dart bench-e2e android

bench-e2e-linux: $(STATE_DIR)/quality_gates.stamp
	@echo === E2E Canary Benchmark (Linux) ===
	@$(DART) run tool/release.dart bench-e2e linux

# Zpetna kompatibilita pro stavovy stamp
$(STATE_DIR)/e2e_canary.stamp: $(STATE_DIR)/e2e_canary_windows.stamp
	@$(call TOUCH,$@)

# 3. Windows Binárka
build/windows/x64/runner/Release/denik_zza.exe: $(STATE_DIR)/quality_gates.stamp windows/runner/resources/app_icon.ico
	@echo === [3/5] Kompilace Windows Release (--analyze-size) ===
	flutter build windows --release --analyze-size --code-size-directory=$(DIST_DIR)/metrics/windows

# 4. Windows Packaging
$(DIST_DIR)/inno.stamp: build/windows/x64/runner/Release/denik_zza.exe windows/installer/inno_setup.iss
	@$(DART) run tool/release.dart package-inno
	@$(call TOUCH,$@)

windows-inno: $(DIST_DIR)/inno.stamp

$(DIST_DIR)/msix.stamp: build/windows/x64/runner/Release/denik_zza.exe
	@$(DART) run tool/release.dart package-msix
	@$(call TOUCH,$@)

windows-msix: $(DIST_DIR)/msix.stamp

$(DIST_DIR)/zip.stamp: build/windows/x64/runner/Release/denik_zza.exe
	@$(DART) run tool/release.dart package-zip
	@$(call TOUCH,$@)

windows-zip: $(DIST_DIR)/zip.stamp

windows-all: windows-inno windows-msix windows-zip

# 5. Android Sideload APK & Play App Bundle (AAB se size analyzou)
$(DIST_DIR)/android_apk.stamp: $(STATE_DIR)/quality_gates.stamp
	@echo === Kompilace Android APK (s analyzou velikosti arm64 a split-per-abi) ===
	flutter build apk --release --target-platform android-arm64 --analyze-size --code-size-directory=$(DIST_DIR)/metrics/android
	flutter build apk --release --split-per-abi
	flutter build apk --release
	@$(DART) run tool/release.dart package-apk
	@$(call TOUCH,$@)

$(DIST_DIR)/android_aab.stamp: $(STATE_DIR)/quality_gates.stamp
	@echo === Kompilace Google Play App Bundle (AAB) ===
	flutter build appbundle --release
	@$(DART) run tool/release.dart package-aab
	@$(call TOUCH,$@)

android-apk: $(DIST_DIR)/android_apk.stamp
android-aab: $(DIST_DIR)/android_aab.stamp
android-all: android-apk android-aab
	@$(DART) run tool/release.dart bench-e2e android

# 6. Web
$(DIST_DIR)/web.stamp: $(STATE_DIR)/quality_gates.stamp
	@echo === Kompilace Web Release ===
	flutter build web --release
	@$(DART) run tool/release.dart package-web
	@$(call TOUCH,$@)

web: $(DIST_DIR)/web.stamp

# 7. Linux Build (nativně na Linuxu nebo přes WSL na Windows)
$(DIST_DIR)/linux.stamp: $(STATE_DIR)/quality_gates.stamp
ifeq ($(OS),Windows_NT)
ifneq ($(strip $(HAS_WSL)),)
	@echo === Kompilace Linux pres WSL ===
	wsl bash -i -c "flutter pub get && flutter build linux --release --analyze-size --code-size-directory=dist/metrics/linux"
	@$(DART) run tool/release.dart package-linux-wsl
	@flutter pub get --offline
	@$(call TOUCH,$@)
else
	@echo [SKIP] WSL neni dostupne pro Linux build na Windows.
endif
else
	@echo === Kompilace nativniho Linux Release ===
	flutter build linux --release --analyze-size --code-size-directory=$(DIST_DIR)/metrics/linux
	@$(DART) run tool/release.dart package-linux-native
	@$(call TOUCH,$@)
endif

linux-wsl: $(DIST_DIR)/linux.stamp
linux-all: $(DIST_DIR)/linux.stamp

# Sestavení všech dostupných platforem podle hostitelského OS + manifest
# Pozn.: Web je prozatím potlačen (bude řešen později)
ifeq ($(OS),Windows_NT)
    AVAILABLE_TARGETS := windows-all android-all
    ifneq ($(strip $(HAS_WSL)),)
        AVAILABLE_TARGETS += linux-wsl
    endif
else
    AVAILABLE_TARGETS := linux-all android-all
endif

release-available: check $(STATE_DIR)/e2e_canary.stamp $(AVAILABLE_TARGETS)
	@echo ------------------------------------------------------------
	@echo [INFO] Sestaveno pro dostupne platformy: $(AVAILABLE_TARGETS)
ifeq ($(OS),Windows_NT)
	@echo [INFO] Preskoceno:
	@echo        - Web (docasne pozastaveno)
	@echo        - Apple macOS/iOS (vyzaduje macOS)
endif
	@echo ------------------------------------------------------------
	@$(MAKE) manifest
	@echo [SUCCESS] Release uspesne dokoncen v dist/

release:
	@$(DART) run tool/release.dart release

release-test:
	@echo === TEST-ONLY RELEASE BUILD (bez produkcnich certifikatu) ===
ifeq ($(OS),Windows_NT)
	@set ALLOW_DEBUG_SIGNING=1&& set MSIX_ALLOW_TEST_CERT=1&& $(MAKE) clean release-available
else
	@ALLOW_DEBUG_SIGNING=1 MSIX_ALLOW_TEST_CERT=1 $(MAKE) clean release-available
endif

manifest:
	@echo === Dokonceni Releasu: Manifest a Kontrolni soucty ===
	@$(DART) run tool/release.dart manifest


clean:
	@$(call RM,$(STATE_DIR)/*)
	@$(call RM,$(DIST_DIR)/*.stamp)
	flutter clean
