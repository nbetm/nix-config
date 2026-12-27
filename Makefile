# System detection
OS_NAME ?= $(shell uname)
OS_DISTRO ?= $(shell \
    if [ -f /etc/nixos/configuration.nix ]; then echo "nixos"; \
    elif [ -f /etc/debian_version ]; then echo "debian"; \
    elif [ "$(OS_NAME)" = "Darwin" ]; then echo "darwin"; \
    else echo "unknown"; fi)

help: ## Show help for each of the Makefile recipes
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-30s\033[0m %s\n", $$1, $$2}'

# ------------------------------------------------------------------------------
# Development
# ------------------------------------------------------------------------------

# Shell dotfile targets
BASH_DOTFILES := configs/shell/dot-bashrc configs/shell/dot-bash_profile configs/shell/dot-blerc configs/sandbox/dot-config/sandbox/bashrc
SH_SCRIPTS := $(shell git ls-files 'configs/*.sh')
BIN_SCRIPTS := $(shell git ls-files 'configs/*/dot-local/bin/*' | xargs grep -l '^\#!/.*bash' 2>/dev/null)
ALL_SHELL := $(BASH_DOTFILES) $(SH_SCRIPTS) $(BIN_SCRIPTS)
SHFMT_FLAGS := -i 4 -ci

# Colors
BLUE := \033[0;34m
GREEN := \033[0;32m
RED := \033[0;31m
NC := \033[0m

define header
	@printf "$(BLUE)-------------------------------------------------------------------------------$(NC)\n"
	@printf "$(BLUE)$(1)$(NC)\n"
	@printf "$(BLUE)-------------------------------------------------------------------------------$(NC)\n"
endef

define run_check
	$(call header,$(1))
	@$(2) && printf "$(GREEN)✓ $(1)$(NC)\n" || (printf "$(RED)✗ $(1)$(NC)\n"; exit 1)
endef

ci: ## Run CI checks (format + flake check + shell lint)
	$(call run_check,nix fmt,nix fmt -- --ci)
	$(call run_check,nix flake check,nix flake check)
	$(call run_check,shellcheck,shellcheck $(ALL_SHELL))
	$(call run_check,shfmt,shfmt $(SHFMT_FLAGS) --diff $(ALL_SHELL))

format: ## Format all nix files
	@nix fmt

check: ## Check flake syntax and run flake checks
	@nix flake check

shellcheck: ## Lint shell scripts
	@shellcheck $(ALL_SHELL)

shellformat: ## Check shell script formatting
	@shfmt $(SHFMT_FLAGS) --diff $(ALL_SHELL)

shellformat-fix: ## Auto-format shell scripts
	@shfmt $(SHFMT_FLAGS) --write $(ALL_SHELL)

repl: ## Start Nix REPL with this flake loaded
	@nix repl --expr 'builtins.getFlake (toString ./.)'

search: ## Search nixpkgs for a package (usage: make search <query>)
	@nix search nixpkgs $(filter-out $@,$(MAKECMDGOALS)) 2>/dev/null

%:
	@:

# ------------------------------------------------------------------------------
# Building & Testing
# ------------------------------------------------------------------------------

build: ## Build system configuration without switching (NixOS/Darwin only)
ifeq ($(OS_DISTRO),nixos)
	nixos-rebuild build --flake .
else ifeq ($(OS_DISTRO),darwin)
	/run/current-system/sw/bin/darwin-rebuild build --flake .
else
	@echo "Build not supported on $(OS_DISTRO)."
	@exit 1
endif

diff: ## Show what would change on next deploy (NixOS only)
ifeq ($(OS_DISTRO),nixos)
	nixos-rebuild build --flake . && nvd diff /run/current-system result
else
	@echo "Diff only supported on NixOS (requires nvd)."
	@exit 1
endif

# ------------------------------------------------------------------------------
# Deployment
# ------------------------------------------------------------------------------

deploy: ## Apply system configuration changes (NixOS/Darwin only)
ifeq ($(OS_DISTRO),nixos)
	nixos-rebuild switch --flake . --sudo
else ifeq ($(OS_DISTRO),darwin)
	sudo /run/current-system/sw/bin/darwin-rebuild switch --flake .
else
	@echo "Deploy not supported on $(OS_DISTRO). Use 'make install' instead."
	@exit 1
endif

debug: ## Deploy with verbose output and trace for troubleshooting
ifeq ($(OS_DISTRO),nixos)
	nixos-rebuild switch --flake . --sudo --show-trace --verbose
else ifeq ($(OS_DISTRO),darwin)
	sudo /run/current-system/sw/bin/darwin-rebuild switch --flake . --show-trace --verbose
else
	@echo "Debug deploy not supported on $(OS_DISTRO)."
	@exit 1
endif

deploy-aphrodite: ## Build aphrodite locally and push it over SSH (run from aura)
	nixos-rebuild switch --flake .#aphrodite --target-host nbetm@192.168.50.198 --sudo

install: ## Install packages (deploy on NixOS/Darwin, profile add elsewhere)
ifeq ($(OS_DISTRO),nixos)
	$(MAKE) deploy
else ifeq ($(OS_DISTRO),darwin)
	$(MAKE) deploy
else
	nix profile add .#dev-tools --refresh
endif

rollback: ## Rollback to previous system generation (NixOS/Darwin only)
ifeq ($(OS_DISTRO),nixos)
	sudo nixos-rebuild switch --rollback
else ifeq ($(OS_DISTRO),darwin)
	sudo /run/current-system/sw/bin/darwin-rebuild switch --rollback
else
	@echo "Rollback not supported on $(OS_DISTRO). Use 'nix profile rollback' manually."
	@exit 1
endif

# ------------------------------------------------------------------------------
# Flake Inputs
# ------------------------------------------------------------------------------

update: ## Update all flake inputs
	nix flake update

upp: ## Update specific flake input (usage: make upp i=nixpkgs-unstable)
	nix flake update $(i)

upgrade: ## Update all flake inputs and deploy
ifeq ($(OS_DISTRO),nixos)
	nix flake update && $(MAKE) deploy
else ifeq ($(OS_DISTRO),darwin)
	nix flake update && $(MAKE) deploy
else
	nix flake update && nix profile upgrade '.*'
endif

# ------------------------------------------------------------------------------
# System Maintenance
# ------------------------------------------------------------------------------

generations: ## List system generations (NixOS/Darwin) or profile history
ifeq ($(OS_DISTRO),nixos)
	sudo nix-env --list-generations --profile /nix/var/nix/profiles/system
else ifeq ($(OS_DISTRO),darwin)
	sudo /run/current-system/sw/bin/darwin-rebuild --list-generations
else
	nix profile history
endif

history: ## View detailed profile history
ifeq ($(OS_DISTRO),nixos)
	nix profile history --profile /nix/var/nix/profiles/system
else ifeq ($(OS_DISTRO),darwin)
	nix profile history --profile /nix/var/nix/profiles/system
else
	nix profile history
endif

clean: ## Remove generations older than 7 days
ifeq ($(OS_DISTRO),nixos)
	sudo nix profile wipe-history --profile /nix/var/nix/profiles/system --older-than 7d
else ifeq ($(OS_DISTRO),darwin)
	sudo nix profile wipe-history --profile /nix/var/nix/profiles/system --older-than 7d
else
	nix profile wipe-history --older-than 7d
endif

gc: ## Garbage collect unused nix store entries
ifeq ($(OS_DISTRO),nixos)
	sudo nix-collect-garbage --delete-old
else ifeq ($(OS_DISTRO),darwin)
	sudo nix-collect-garbage --delete-old
else
	nix-collect-garbage --delete-old
endif
