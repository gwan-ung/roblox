.PHONY: lint typecheck test luau-test build arch gc ci

PYTHON ?= python3

lint:
	selene src
	stylua --check src

typecheck:
	$(PYTHON) scripts/luau/typecheck.py

test:
	$(PYTHON) -m unittest discover -s tests -t . -p "test_*.py"

luau-test:
	$(PYTHON) scripts/luau/run_tests.py

build:
	mkdir -p build
	rojo build -o build/game.rbxl

arch:
	$(PYTHON) scripts/arch/check.py

gc:
	$(PYTHON) scripts/gc/run_all.py

ci: lint typecheck test luau-test build
