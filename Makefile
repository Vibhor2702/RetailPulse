.PHONY: help setup install lint compile test run snapshot docs serve clean

help:
	@echo "RetailPulse — Snowflake + dbt Analytics Platform"
	@echo ""
	@echo "Usage:"
	@echo "  make setup          Install all Python + dbt dependencies"
	@echo "  make install        Install dbt packages"
	@echo "  make lint           Run SQLFluff linter on dbt models"
	@echo "  make compile        Compile dbt project (no execution)"
	@echo "  make test           Run dbt tests (generic + singular)"
	@echo "  make run            Full dbt run (staging → marts)"
	@echo "  make run-prod       Full dbt run in prod target"
	@echo "  make snapshot       Run dbt snapshots (SCD2)"
	@echo "  make docs           Generate dbt documentation"
	@echo "  make serve          Serve dbt docs locally at :8080"
	@echo "  make ingest-batch   Run batch ingestion (Olist CSVs → Snowpipe)"
	@echo "  make stream-start   Start synthetic clickstream generator"
	@echo "  make clean          Remove dbt target/ and logs/"

setup:
	pip install -r ingestion/batch/requirements.txt
	pip install -r ingestion/streaming/requirements.txt
	pip install dbt-snowflake sqlfluff sqlfluff-templater-dbt elementary-data

install:
	cd retailpulse_dbt && dbt deps

lint:
	cd retailpulse_dbt && sqlfluff lint models/ --dialect snowflake

lint-fix:
	cd retailpulse_dbt && sqlfluff fix models/ --dialect snowflake

compile:
	cd retailpulse_dbt && dbt compile

test:
	cd retailpulse_dbt && dbt test

test-staging:
	cd retailpulse_dbt && dbt test --select staging

run:
	cd retailpulse_dbt && dbt run

run-prod:
	cd retailpulse_dbt && dbt run --target prod

build:
	cd retailpulse_dbt && dbt build

snapshot:
	cd retailpulse_dbt && dbt snapshot

freshness:
	cd retailpulse_dbt && dbt source freshness

docs:
	cd retailpulse_dbt && dbt docs generate

serve:
	cd retailpulse_dbt && dbt docs serve --port 8080

elementary:
	cd retailpulse_dbt && edr run

ingest-batch:
	python ingestion/batch/download_olist.py
	python ingestion/batch/upload_to_stage.py
	python ingestion/batch/trigger_snowpipe.py

stream-start:
	python ingestion/streaming/event_generator.py

clean:
	rm -rf retailpulse_dbt/target/
	rm -rf retailpulse_dbt/logs/
	rm -rf retailpulse_dbt/dbt_packages/
