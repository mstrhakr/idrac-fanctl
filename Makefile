.SHELLFLAGS := -eu -o pipefail -c
SHELL := bash
.DEFAULT_GOAL := help
.PHONY: help run build test test-go vet fmt check check-go check-container

help:
	@echo "make test        Run race-enabled Go tests"
	@echo "make check       Test, vet, check formatting, and build"
	@echo "make build       Build bin/idrac-fanctl"
	@echo "make run         Start the controller (requires iDRAC access)"
	@echo "make check-container  Build the container image"

run:
	go run ./cmd/controller

build:
	go build -trimpath -o bin/idrac-fanctl ./cmd/controller

test: test-go

test-go:
	CGO_ENABLED=1 go test -race -count=1 ./...

vet:
	go vet ./...

fmt:
	gofmt -w cmd

check-go: vet test-go
	@test -z "$$(gofmt -l cmd)" || (echo "Run make fmt"; exit 1)
	$(MAKE) build

check: check-go

check-container:
	docker build -t idrac-fanctl:ci .
