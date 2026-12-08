BINARY   := p1x
VERSION  ?= 0.0.0-dev
BINDIR   := bin
INSTALL  := $(HOME)/.local/bin
LDFLAGS  := -s -w -X github.com/p1x-vmw/p1x-space/internal/spec.Version=$(VERSION)

.PHONY: all build test lint generate install clean

all: build lint test

build:
	@mkdir -p $(BINDIR)
	CGO_ENABLED=0 go build -trimpath -ldflags "$(LDFLAGS)" -o $(BINDIR)/$(BINARY) ./cmd/p1x

test:
	CGO_ENABLED=0 go test -race ./...

lint:
	go vet ./...
	@command -v staticcheck >/dev/null 2>&1 && staticcheck ./... || echo "warn: staticcheck not installed"
	@command -v shellcheck >/dev/null 2>&1 && find p1x-specs/scripts assets -type f \( -name '*.sh' -o -name 'p1x-*' \) -exec shellcheck {} + || echo "warn: shellcheck not installed"
	@command -v gitleaks >/dev/null 2>&1 && gitleaks detect --no-git --redact || echo "warn: gitleaks not installed"

generate:
	@command -v redocly >/dev/null 2>&1 && redocly lint api/p1xd.openapi.yaml || echo "warn: redocly not installed"
	@command -v oapi-codegen >/dev/null 2>&1 && oapi-codegen -config api/oapi-codegen.yaml api/p1xd.openapi.yaml || echo "warn: oapi-codegen not installed"

install: build
	@mkdir -p $(INSTALL)
	install -m 755 $(BINDIR)/$(BINARY) $(INSTALL)/$(BINARY)

clean:
	rm -rf $(BINDIR) dist/
