.PHONY: lint test build arch gc ci

lint:
	selene src
	stylua --check src

test:
	python3 -m unittest discover -s tests -t . -p "test_*.py"

build:
	rojo build -o build/game.rbxl

arch:
	python3 scripts/arch/check.py

gc:
	python3 scripts/gc/run_all.py

ci: lint test build
