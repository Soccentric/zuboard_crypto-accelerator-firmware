# Makefile for Xilinx Vitis Platform and Firmware Generation
# Target Device: xczu1cg-sbva484-1-e (Zynq UltraScale+)
# Usage: make [target] [variables]

#==============================================================================
# Configuration Variables
#==============================================================================

# Required variables - defaults configured for this project
XSA_FILE ?= xsa/zuboard_pwm_project.xsa
WORKSPACE ?= ./workspace
PLATFORM_NAME ?= zuboard_platform
APP_NAME ?= zuboard_app

# Optional variables - configured for Zynq UltraScale+ (ZU+) Cortex-R5
# Supported processors: psu_cortexa53_0, psu_cortexa53_1, psu_cortexr5_0, psu_cortexr5_1, psu_pmu_0
PROC_TYPE ?= psu_cortexr5_0
OS_TYPE ?= standalone
APP_TEMPLATE ?= Hello World

# Paths - batch mode (no GUI, headless)
# -quiet: silent mode, -no-ini: skip initialization file
XSCT := xsct -quiet -no-ini

# Headless environment settings
export DISPLAY :=
export AWT_TOOLKIT := MToolkit
export JAVA_TOOL_OPTIONS := -Djava.awt.headless=true
PLATFORM_DIR := $(WORKSPACE)/$(PLATFORM_NAME)
APP_DIR := $(WORKSPACE)/$(APP_NAME)
BUILD_DIR := $(WORKSPACE)
TCL_DIR := $(BUILD_DIR)/tcl_scripts

# Application source files (if custom)
APP_SOURCES ?=

# Colors for output (use printf for portability)
COLOR_RESET := \033[0m
COLOR_GREEN := \033[32m
COLOR_YELLOW := \033[33m
COLOR_BLUE := \033[34m
COLOR_RED := \033[31m

# Echo command with escape sequence support
ECHO := @printf

#==============================================================================
# Main Targets
#==============================================================================

.PHONY: all clean platform app help info check rebuild workspace
.PHONY: rebuild-app clean-app elf-path package build-all

# Default target - uses single session build for Vitis 2024.2 compatibility
all: check
	@if [ -d "$(APP_DIR)" ]; then \
		printf "$(COLOR_GREEN)✓ Build already exists$(COLOR_RESET)\n"; \
		printf "$(COLOR_BLUE)Platform: $(PLATFORM_DIR)$(COLOR_RESET)\n"; \
		printf "$(COLOR_BLUE)Application: $(APP_DIR)$(COLOR_RESET)\n"; \
		printf "$(COLOR_YELLOW)  Use 'make rebuild' to rebuild everything$(COLOR_RESET)\n"; \
	elif [ -d "$(PLATFORM_DIR)" ]; then \
		$(MAKE) app; \
		printf "$(COLOR_GREEN)✓ Build completed successfully$(COLOR_RESET)\n"; \
		printf "$(COLOR_BLUE)Platform: $(PLATFORM_DIR)$(COLOR_RESET)\n"; \
		printf "$(COLOR_BLUE)Application: $(APP_DIR)$(COLOR_RESET)\n"; \
	else \
		$(MAKE) build-all; \
		printf "$(COLOR_BLUE)Platform: $(PLATFORM_DIR)$(COLOR_RESET)\n"; \
		printf "$(COLOR_BLUE)Application: $(APP_DIR)$(COLOR_RESET)\n"; \
	fi

# Check prerequisites
check:
	$(ECHO) "$(COLOR_YELLOW)Checking prerequisites...$(COLOR_RESET)\n"
	@command -v $(XSCT) >/dev/null 2>&1 || \
		{ printf "$(COLOR_RED)✗ XSCT not found. Please source Vitis settings.sh$(COLOR_RESET)\n"; \
		  printf "  Run: source /tools/Xilinx/Vitis/2024.2/settings64.sh\n"; exit 1; }
	@test -f $(XSA_FILE) || \
		{ printf "$(COLOR_RED)✗ XSA file not found: $(XSA_FILE)$(COLOR_RESET)\n"; exit 1; }
	$(ECHO) "$(COLOR_GREEN)✓ Prerequisites checked$(COLOR_RESET)\n"

# Create workspace
workspace:
	$(ECHO) "$(COLOR_YELLOW)Creating workspace...$(COLOR_RESET)\n"
	@mkdir -p $(WORKSPACE)
	@mkdir -p $(TCL_DIR)
	$(ECHO) "$(COLOR_GREEN)✓ Workspace created$(COLOR_RESET)\n"

# Build platform only (skip if already exists)
platform: workspace check
	@if [ -d "$(PLATFORM_DIR)" ]; then \
		printf "$(COLOR_GREEN)✓ Platform already exists: $(PLATFORM_NAME)$(COLOR_RESET)\n"; \
	else \
		printf "$(COLOR_YELLOW)Building platform: $(PLATFORM_NAME)...$(COLOR_RESET)\n"; \
		echo "setws $(realpath $(WORKSPACE))" > $(TCL_DIR)/create_platform.tcl; \
		echo "platform create -name $(PLATFORM_NAME) \\" >> $(TCL_DIR)/create_platform.tcl; \
		echo "    -hw $(realpath $(XSA_FILE)) \\" >> $(TCL_DIR)/create_platform.tcl; \
		echo "    -proc $(PROC_TYPE) \\" >> $(TCL_DIR)/create_platform.tcl; \
		echo "    -os $(OS_TYPE)" >> $(TCL_DIR)/create_platform.tcl; \
		echo "platform write" >> $(TCL_DIR)/create_platform.tcl; \
		echo "platform generate" >> $(TCL_DIR)/create_platform.tcl; \
		echo "puts \"Platform creation completed\"" >> $(TCL_DIR)/create_platform.tcl; \
		echo "exit" >> $(TCL_DIR)/create_platform.tcl; \
		if ! $(XSCT) $(TCL_DIR)/create_platform.tcl; then \
			printf "$(COLOR_RED)✗ Platform build failed$(COLOR_RESET)\n"; \
			exit 1; \
		fi; \
		if [ ! -d "$(PLATFORM_DIR)" ]; then \
			printf "$(COLOR_RED)✗ Platform directory not created$(COLOR_RESET)\n"; \
			exit 1; \
		fi; \
		printf "$(COLOR_GREEN)✓ Platform built successfully$(COLOR_RESET)\n"; \
	fi

# Build application (skip if already exists)
# NOTE: Vitis 2024.2 requires platform and app creation in same xsct session
# The app target tries to use existing platform; use 'make build-all' for fresh build
app: workspace check
	@if [ -d "$(APP_DIR)" ]; then \
		printf "$(COLOR_GREEN)✓ Application already exists: $(APP_NAME)$(COLOR_RESET)\n"; \
		printf "$(COLOR_YELLOW)  Use 'make rebuild-app' to rebuild$(COLOR_RESET)\n"; \
	elif [ -d "$(PLATFORM_DIR)" ]; then \
		printf "$(COLOR_YELLOW)Building application: $(APP_NAME)...$(COLOR_RESET)\n"; \
		echo "setws $(realpath $(WORKSPACE))" > $(TCL_DIR)/create_app.tcl; \
		echo "platform read $(realpath $(PLATFORM_DIR))/platform.spr" >> $(TCL_DIR)/create_app.tcl; \
		echo "platform active $(PLATFORM_NAME)" >> $(TCL_DIR)/create_app.tcl; \
		if [ -z "$(APP_SOURCES)" ]; then \
			echo "app create -name $(APP_NAME) \\" >> $(TCL_DIR)/create_app.tcl; \
			echo "    -platform $(PLATFORM_NAME) \\" >> $(TCL_DIR)/create_app.tcl; \
			echo "    -domain standalone_domain \\" >> $(TCL_DIR)/create_app.tcl; \
			echo "    -template {$(APP_TEMPLATE)}" >> $(TCL_DIR)/create_app.tcl; \
		else \
			echo "app create -name $(APP_NAME) \\" >> $(TCL_DIR)/create_app.tcl; \
			echo "    -platform $(PLATFORM_NAME) \\" >> $(TCL_DIR)/create_app.tcl; \
			echo "    -domain standalone_domain \\" >> $(TCL_DIR)/create_app.tcl; \
			echo "    -template {Empty Application(C)}" >> $(TCL_DIR)/create_app.tcl; \
			for src in $(APP_SOURCES); do \
				echo "importsources -name $(APP_NAME) -path $$(realpath $$src)" >> $(TCL_DIR)/create_app.tcl; \
			done; \
		fi; \
		echo "app build -name $(APP_NAME)" >> $(TCL_DIR)/create_app.tcl; \
		echo "puts \"Application build completed\"" >> $(TCL_DIR)/create_app.tcl; \
		echo "exit" >> $(TCL_DIR)/create_app.tcl; \
		if ! $(XSCT) $(TCL_DIR)/create_app.tcl; then \
			printf "$(COLOR_RED)✗ Application build failed$(COLOR_RESET)\n"; \
			exit 1; \
		fi; \
		if [ ! -d "$(APP_DIR)" ]; then \
			printf "$(COLOR_RED)✗ Application directory not created$(COLOR_RESET)\n"; \
			exit 1; \
		fi; \
		printf "$(COLOR_GREEN)✓ Application built successfully$(COLOR_RESET)\n"; \
	else \
		printf "$(COLOR_YELLOW)Platform not found. Building everything in single session...$(COLOR_RESET)\n"; \
		$(MAKE) build-all; \
	fi

# Build platform and app in single xsct session (required for Vitis 2024.2 fresh builds)
build-all: workspace check
	$(ECHO) "$(COLOR_YELLOW)Building platform and app in single session...$(COLOR_RESET)\n"
	@echo "setws $(realpath $(WORKSPACE))" > $(TCL_DIR)/build_all.tcl
	@echo "" >> $(TCL_DIR)/build_all.tcl
	@echo "# Create platform" >> $(TCL_DIR)/build_all.tcl
	@echo "puts \"Creating platform: $(PLATFORM_NAME)...\"" >> $(TCL_DIR)/build_all.tcl
	@echo "platform create -name $(PLATFORM_NAME) \\" >> $(TCL_DIR)/build_all.tcl
	@echo "    -hw $(realpath $(XSA_FILE)) \\" >> $(TCL_DIR)/build_all.tcl
	@echo "    -proc $(PROC_TYPE) \\" >> $(TCL_DIR)/build_all.tcl
	@echo "    -os $(OS_TYPE)" >> $(TCL_DIR)/build_all.tcl
	@echo "" >> $(TCL_DIR)/build_all.tcl
	@echo "platform write" >> $(TCL_DIR)/build_all.tcl
	@echo "platform generate" >> $(TCL_DIR)/build_all.tcl
	@echo "" >> $(TCL_DIR)/build_all.tcl
	@echo "# Create application in same session" >> $(TCL_DIR)/build_all.tcl
	@echo "puts \"Creating application: $(APP_NAME)...\"" >> $(TCL_DIR)/build_all.tcl
	@if [ -z "$(APP_SOURCES)" ]; then \
		echo "app create -name $(APP_NAME) \\" >> $(TCL_DIR)/build_all.tcl; \
		echo "    -platform $(PLATFORM_NAME) \\" >> $(TCL_DIR)/build_all.tcl; \
		echo "    -domain standalone_domain \\" >> $(TCL_DIR)/build_all.tcl; \
		echo "    -template {$(APP_TEMPLATE)}" >> $(TCL_DIR)/build_all.tcl; \
	else \
		echo "app create -name $(APP_NAME) \\" >> $(TCL_DIR)/build_all.tcl; \
		echo "    -platform $(PLATFORM_NAME) \\" >> $(TCL_DIR)/build_all.tcl; \
		echo "    -domain standalone_domain \\" >> $(TCL_DIR)/build_all.tcl; \
		echo "    -template {Empty Application(C)}" >> $(TCL_DIR)/build_all.tcl; \
		for src in $(APP_SOURCES); do \
			echo "importsources -name $(APP_NAME) -path $$(realpath $$src)" >> $(TCL_DIR)/build_all.tcl; \
		done; \
	fi
	@echo "" >> $(TCL_DIR)/build_all.tcl
	@echo "puts \"Building application...\"" >> $(TCL_DIR)/build_all.tcl
	@echo "app build -name $(APP_NAME)" >> $(TCL_DIR)/build_all.tcl
	@echo "" >> $(TCL_DIR)/build_all.tcl
	@echo "puts \"Build completed successfully!\"" >> $(TCL_DIR)/build_all.tcl
	@echo "exit" >> $(TCL_DIR)/build_all.tcl
	@if ! $(XSCT) $(TCL_DIR)/build_all.tcl; then \
		printf "$(COLOR_RED)✗ Build failed$(COLOR_RESET)\n"; \
		exit 1; \
	fi
	@if [ ! -d "$(APP_DIR)" ]; then \
		printf "$(COLOR_RED)✗ Application directory not created$(COLOR_RESET)\n"; \
		exit 1; \
	fi
	$(ECHO) "$(COLOR_GREEN)✓ Build completed successfully$(COLOR_RESET)\n"

# Rebuild application only
rebuild-app:
	$(ECHO) "$(COLOR_YELLOW)Rebuilding application: $(APP_NAME)...$(COLOR_RESET)\n"
	@echo "setws $(WORKSPACE)" > $(TCL_DIR)/rebuild_app.tcl
	@echo "platform read $(PLATFORM_DIR)/platform.spr" >> $(TCL_DIR)/rebuild_app.tcl
	@echo "platform active $(PLATFORM_NAME)" >> $(TCL_DIR)/rebuild_app.tcl
	@echo "app clean -name $(APP_NAME)" >> $(TCL_DIR)/rebuild_app.tcl
	@echo "app build -name $(APP_NAME)" >> $(TCL_DIR)/rebuild_app.tcl
	@echo "puts \"Application rebuilt\"" >> $(TCL_DIR)/rebuild_app.tcl
	@echo "exit" >> $(TCL_DIR)/rebuild_app.tcl
	@$(XSCT) $(TCL_DIR)/rebuild_app.tcl
	$(ECHO) "$(COLOR_GREEN)✓ Application rebuilt successfully$(COLOR_RESET)\n"

# Rebuild everything
rebuild: clean all

# Clean build artifacts
clean:
	$(ECHO) "$(COLOR_YELLOW)Cleaning build artifacts...$(COLOR_RESET)\n"
	@rm -rf $(WORKSPACE)
	$(ECHO) "$(COLOR_GREEN)✓ Clean completed$(COLOR_RESET)\n"

# Clean only application
clean-app:
	$(ECHO) "$(COLOR_YELLOW)Cleaning application...$(COLOR_RESET)\n"
	@rm -rf $(APP_DIR)
	$(ECHO) "$(COLOR_GREEN)✓ Application cleaned$(COLOR_RESET)\n"

# Force rebuild platform (even if exists)
force-platform: clean-platform platform

# Clean only platform
clean-platform:
	$(ECHO) "$(COLOR_YELLOW)Cleaning platform...$(COLOR_RESET)\n"
	@rm -rf $(PLATFORM_DIR)
	$(ECHO) "$(COLOR_GREEN)✓ Platform cleaned$(COLOR_RESET)\n"

# Show build information
info:
	$(ECHO) "$(COLOR_BLUE)================================\n"
	$(ECHO) "Vitis Build Configuration\n"
	$(ECHO) "================================$(COLOR_RESET)\n"
	$(ECHO) "XSA File:        $(XSA_FILE)\n"
	$(ECHO) "Workspace:       $(WORKSPACE)\n"
	$(ECHO) "Platform Name:   $(PLATFORM_NAME)\n"
	$(ECHO) "Application:     $(APP_NAME)\n"
	$(ECHO) "Processor:       $(PROC_TYPE)\n"
	$(ECHO) "OS Type:         $(OS_TYPE)\n"
	$(ECHO) "Template:        $(APP_TEMPLATE)\n"
	$(ECHO) "Sources:         $(APP_SOURCES)\n"
	$(ECHO) "$(COLOR_BLUE)================================$(COLOR_RESET)\n"
	@if [ -d "$(PLATFORM_DIR)" ]; then \
		printf "$(COLOR_GREEN)Platform exists: Yes$(COLOR_RESET)\n"; \
	else \
		printf "$(COLOR_YELLOW)Platform exists: No$(COLOR_RESET)\n"; \
	fi
	@if [ -d "$(APP_DIR)" ]; then \
		printf "$(COLOR_GREEN)Application exists: Yes$(COLOR_RESET)\n"; \
	else \
		printf "$(COLOR_YELLOW)Application exists: No$(COLOR_RESET)\n"; \
	fi

# Generate ELF location
elf-path:
	@ELF=$$(find $(APP_DIR) -name "*.elf" 2>/dev/null | head -1); \
	if [ -n "$$ELF" ]; then \
		printf "$(COLOR_GREEN)ELF found: $$ELF$(COLOR_RESET)\n"; \
	else \
		printf "$(COLOR_YELLOW)No ELF found. Build the application first.$(COLOR_RESET)\n"; \
	fi

# Package for deployment
package: all
	$(ECHO) "$(COLOR_YELLOW)Packaging application...$(COLOR_RESET)\n"
	@mkdir -p $(BUILD_DIR)/package
	@find $(APP_DIR) -name "*.elf" -exec cp {} $(BUILD_DIR)/package/ \;
	@cp $(XSA_FILE) $(BUILD_DIR)/package/ 2>/dev/null || true
	$(ECHO) "$(COLOR_GREEN)✓ Package created in $(BUILD_DIR)/package$(COLOR_RESET)\n"
	@ls -la $(BUILD_DIR)/package/

# Help
help:
	$(ECHO) "$(COLOR_BLUE)Vitis Makefile for xczu1cg-sbva484-1-e (Zynq UltraScale+)$(COLOR_RESET)\n"
	$(ECHO) "$(COLOR_BLUE)Vitis 2024.2 Compatible - Batch/Headless Mode$(COLOR_RESET)\n"
	$(ECHO) "$(COLOR_BLUE)Available Targets:$(COLOR_RESET)\n"
	@echo ""
	$(ECHO) "  $(COLOR_GREEN)make all$(COLOR_RESET)              - Build platform and application (default)\n"
	$(ECHO) "  $(COLOR_GREEN)make build-all$(COLOR_RESET)        - Force single-session build (Vitis 2024.2)\n"
	$(ECHO) "  $(COLOR_GREEN)make platform$(COLOR_RESET)         - Build platform only (skips if exists)\n"
	$(ECHO) "  $(COLOR_GREEN)make app$(COLOR_RESET)              - Build application only (skips if exists)\n"
	$(ECHO) "  $(COLOR_GREEN)make rebuild-app$(COLOR_RESET)      - Rebuild application\n"
	$(ECHO) "  $(COLOR_GREEN)make rebuild$(COLOR_RESET)          - Clean and rebuild everything\n"
	$(ECHO) "  $(COLOR_GREEN)make clean$(COLOR_RESET)            - Remove all build artifacts\n"
	$(ECHO) "  $(COLOR_GREEN)make clean-app$(COLOR_RESET)        - Remove application only\n"
	$(ECHO) "  $(COLOR_GREEN)make clean-platform$(COLOR_RESET)   - Remove platform only\n"
	$(ECHO) "  $(COLOR_GREEN)make force-platform$(COLOR_RESET)   - Force rebuild platform\n"
	$(ECHO) "  $(COLOR_GREEN)make package$(COLOR_RESET)          - Package ELF for deployment\n"
	$(ECHO) "  $(COLOR_GREEN)make info$(COLOR_RESET)             - Show build configuration\n"
	$(ECHO) "  $(COLOR_GREEN)make elf-path$(COLOR_RESET)         - Show path to generated ELF\n"
	$(ECHO) "  $(COLOR_GREEN)make check$(COLOR_RESET)            - Check prerequisites\n"
	@echo ""
	$(ECHO) "$(COLOR_BLUE)Configuration Variables:$(COLOR_RESET)\n"
	@echo "  XSA_FILE=<file>         - Hardware specification file (default: xsa/zuboard_pwm_project.xsa)"
	@echo "  WORKSPACE=<dir>         - Build workspace directory (default: ./workspace)"
	@echo "  PLATFORM_NAME=<name>    - Platform name (default: zuboard_platform)"
	@echo "  APP_NAME=<name>         - Application name (default: zuboard_app)"
	@echo "  PROC_TYPE=<processor>   - Processor type (default: psu_cortexr5_0)"
	@echo "  OS_TYPE=<os>            - OS type (default: standalone)"
	@echo "  APP_TEMPLATE=<template> - Application template (default: Hello World)"
	@echo "  APP_SOURCES=<files>     - Custom source files"
	@echo ""
	$(ECHO) "$(COLOR_BLUE)Supported Processors for ZU+:$(COLOR_RESET)\n"
	@echo "  psu_cortexa53_0, psu_cortexa53_1  - Cortex-A53 APU cores"
	@echo "  psu_cortexr5_0, psu_cortexr5_1    - Cortex-R5 RPU cores"
	@echo "  psu_pmu_0                         - Platform Management Unit"
	@echo ""
	$(ECHO) "$(COLOR_BLUE)Examples:$(COLOR_RESET)\n"
	@echo "  make                                    # Build with defaults"
	@echo "  make info                               # Show current configuration"
	@echo "  make APP_NAME=pwm_controller            # Custom app name"
	@echo "  make PROC_TYPE=psu_cortexr5_0           # Build for R5 core"
	@echo "  make OS_TYPE=freertos10_xilinx          # Use FreeRTOS"
	@echo "  make APP_SOURCES=\"main.c utils.c\"       # Custom sources"
	@echo "  make rebuild-app                        # Rebuild after code changes"
	@echo "  make package                            # Create deployment package"

#==============================================================================
# Special Targets
#==============================================================================

.PHONY: force-platform clean-platform

.DEFAULT_GOAL := all

# Disable built-in rules for cleaner output
.SUFFIXES: