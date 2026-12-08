BINARY   := p1x
VERSION  ?= 0.0.0-dev
BINDIR   := bin
INSTALL  := $(HOME)/.local/bin
LDFLAGS  := -s -w -X github.com/p1x-ai/space/internal/spec.Version=$(VERSION)

.PHONY: all build test lint generate install clean

all: build lint test

build:
	@mkdir -p $(BINDIR)
	CGO_ENABLED=0 go build -trimpath -ldflags "$(LDFLAGS)" -o $(BINDIR)/$(BINARY) ./cmd/p1x

test:
	@if command -v gcc >/dev/null 2>&1; then CGO_ENABLED=1 go test -race ./...; else CGO_ENABLED=0 go test ./...; fi

lint:
	go vet ./...
	@command -v staticcheck >/dev/null 2>&1 && staticcheck ./... || echo "warn: staticcheck not installed"
	@if command -v shellcheck >/dev/null 2>&1; then find assets/scripts -type f \( -name '*.sh' -o -name 'p1x-*' \) -exec shellcheck {} +; else echo "warn: shellcheck not installed"; fi
	@command -v gitleaks >/dev/null 2>&1 && gitleaks detect --no-git --redact || echo "warn: gitleaks not installed"

generate:
	@command -v redocly >/dev/null 2>&1 && redocly lint api/p1xd.openapi.yaml || echo "warn: redocly not installed"
	@command -v oapi-codegen >/dev/null 2>&1 && oapi-codegen -config api/oapi-codegen.yaml api/p1xd.openapi.yaml || echo "warn: oapi-codegen not installed"

install: build
	@mkdir -p $(INSTALL)
	install -m 755 $(BINDIR)/$(BINARY) $(INSTALL)/$(BINARY)

clean:
	rm -rf $(BINDIR) dist/
