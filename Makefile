# Echo Service Makefile (Deno)
# Build, push, and test the echo service container

# Variables
IMAGE_NAME ?= echo-service
IMAGE_TAG ?= latest
REGISTRY ?= quay.io
REGISTRY_USER ?= $(USER)
FULL_IMAGE = $(REGISTRY)/$(REGISTRY_USER)/$(IMAGE_NAME):$(IMAGE_TAG)
CONTAINER_RUNTIME ?= podman

# Colors for output
CYAN = \033[0;36m
GREEN = \033[0;32m
YELLOW = \033[0;33m
RED = \033[0;31m
NC = \033[0m # No Color

.PHONY: help
help: ## Show this help message
	@echo "$(CYAN)Echo Service Build System (Deno)$(NC)"
	@echo ""
	@echo "Available targets:"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(GREEN)%-20s$(NC) %s\n", $$1, $$2}'
	@echo ""
	@echo "$(CYAN)Configuration:$(NC)"
	@echo "  IMAGE_NAME:       $(IMAGE_NAME)"
	@echo "  IMAGE_TAG:        $(IMAGE_TAG)"
	@echo "  REGISTRY:         $(REGISTRY)"
	@echo "  REGISTRY_USER:    $(REGISTRY_USER)"
	@echo "  FULL_IMAGE:       $(FULL_IMAGE)"
	@echo "  CONTAINER_RUNTIME: $(CONTAINER_RUNTIME)"

.PHONY: run-local
run-local: ## Run the service locally with Deno
	@echo "$(CYAN)Starting echo service with Deno...$(NC)"
	deno run --allow-net --allow-env echo-service.ts

.PHONY: build
build: ## Build the container image
	@echo "$(CYAN)Building image: $(FULL_IMAGE)$(NC)"
	$(CONTAINER_RUNTIME) build -f Containerfile -t $(FULL_IMAGE) .
	@echo "$(GREEN)Build complete!$(NC)"

.PHONY: build-no-cache
build-no-cache: ## Build the container image without cache
	@echo "$(CYAN)Building image (no cache): $(FULL_IMAGE)$(NC)"
	$(CONTAINER_RUNTIME) build --no-cache -f Containerfile -t $(FULL_IMAGE) .
	@echo "$(GREEN)Build complete!$(NC)"

.PHONY: push
push: ## Push the container image to registry
	@echo "$(CYAN)Pushing image: $(FULL_IMAGE)$(NC)"
	$(CONTAINER_RUNTIME) push $(FULL_IMAGE)
	@echo "$(GREEN)Push complete!$(NC)"

.PHONY: login
login: ## Login to the container registry
	@echo "$(CYAN)Logging in to $(REGISTRY)$(NC)"
	$(CONTAINER_RUNTIME) login $(REGISTRY)

.PHONY: run
run: ## Run the container locally
	@echo "$(CYAN)Starting echo service container...$(NC)"
	$(CONTAINER_RUNTIME) run --rm -it \
		-p 8080:8080 \
		--name echo-service \
		$(FULL_IMAGE)

.PHONY: run-detached
run-detached: ## Run the container in detached mode
	@echo "$(CYAN)Starting echo service container in background...$(NC)"
	$(CONTAINER_RUNTIME) run -d \
		-p 8080:8080 \
		--name echo-service \
		$(FULL_IMAGE)
	@echo "$(GREEN)Container started! Use 'make logs' to view logs$(NC)"

.PHONY: stop
stop: ## Stop the running container
	@echo "$(CYAN)Stopping echo service container...$(NC)"
	-$(CONTAINER_RUNTIME) stop echo-service 2>/dev/null || true
	-$(CONTAINER_RUNTIME) rm echo-service 2>/dev/null || true
	@echo "$(GREEN)Container stopped$(NC)"

.PHONY: logs
logs: ## View container logs
	$(CONTAINER_RUNTIME) logs -f echo-service

.PHONY: test
test: ## Test the service (requires running container)
	@echo "$(CYAN)Testing echo service...$(NC)"
	@echo ""
	@echo "$(YELLOW)Test 1: Health check$(NC)"
	@curl -s http://localhost:8080/health | jq . 2>/dev/null || curl -s http://localhost:8080/health
	@echo ""
	@echo "$(YELLOW)Test 2: GET request with query params$(NC)"
	@curl -s "http://localhost:8080/test/path?foo=bar&baz=qux" | jq . 2>/dev/null || curl -s "http://localhost:8080/test/path?foo=bar&baz=qux"
	@echo ""
	@echo "$(YELLOW)Test 3: POST with JSON$(NC)"
	@curl -s -X POST http://localhost:8080/api/v1/test \
		-H "Content-Type: application/json" \
		-d '{"message":"Hello from test","timestamp":"'$$(date -Iseconds)'"}' | jq . 2>/dev/null || \
	curl -s -X POST http://localhost:8080/api/v1/test \
		-H "Content-Type: application/json" \
		-d '{"message":"Hello from test","timestamp":"'$$(date -Iseconds)'"}'
	@echo ""
	@echo "$(YELLOW)Test 4: PUT request$(NC)"
	@curl -s -X PUT http://localhost:8080/resource/123 \
		-H "Content-Type: application/json" \
		-d '{"id":123,"status":"updated"}' | jq . 2>/dev/null || \
	curl -s -X PUT http://localhost:8080/resource/123 \
		-H "Content-Type: application/json" \
		-d '{"id":123,"status":"updated"}'
	@echo ""
	@echo "$(GREEN)Tests complete! Check container logs with 'make logs'$(NC)"

.PHONY: test-local
test-local: run-detached ## Build, run, and test the service locally
	@echo "$(YELLOW)Waiting for service to start...$(NC)"
	@sleep 3
	@$(MAKE) test
	@echo ""
	@echo "$(CYAN)Container is still running. Use 'make logs' to view logs or 'make stop' to stop it$(NC)"

.PHONY: full-cycle
full-cycle: build push ## Build and push the image

.PHONY: deploy-openshift
deploy-openshift: ## Create OpenShift deployment manifests
	@echo "$(CYAN)Generating OpenShift deployment manifests...$(NC)"
	@mkdir -p manifests
	@sed 's|IMAGE_PLACEHOLDER|$(FULL_IMAGE)|g' deployment.yaml.template > manifests/deployment.yaml
	@echo "$(GREEN)Manifests created in manifests/deployment.yaml$(NC)"
	@echo "$(YELLOW)To deploy: oc apply -f manifests/deployment.yaml$(NC)"

.PHONY: clean
clean: stop ## Clean up containers and images
	@echo "$(CYAN)Cleaning up...$(NC)"
	-$(CONTAINER_RUNTIME) rmi $(FULL_IMAGE) 2>/dev/null || true
	@echo "$(GREEN)Cleanup complete$(NC)"

.PHONY: inspect
inspect: ## Inspect the built image
	$(CONTAINER_RUNTIME) inspect $(FULL_IMAGE)

.PHONY: size
size: ## Show image size
	@echo "$(CYAN)Image size:$(NC)"
	@$(CONTAINER_RUNTIME) images $(FULL_IMAGE) --format "{{.Repository}}:{{.Tag}} - {{.Size}}"

.DEFAULT_GOAL := help
