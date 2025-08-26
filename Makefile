
.PHONY: prep train infer api

prep:
	python src/data_prep.py --help

train:
	python src/train.py --help

infer:
	python src/inference.py --help

api:
	uvicorn src.api:app --host 0.0.0.0 --port 8000
