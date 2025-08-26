
# Scalable Recsys on Coiled + Dask + PyTorch

A production-style, **Python-first, infra-light** recommendation pipeline that scales from your laptop to 100+ workers using **Coiled**.  
No Kubernetes, no manual Docker—you write Python, Coiled provisions/tears down the cluster in **your cloud account**.

## What you get
- **Data engineering at scale** with Dask
- **Distributed training** (parallel HPO or multi-GPU launches) with PyTorch
- **Batch inference** to compute top-N recommendations for all users
- **FastAPI demo** to serve recommendations
- Reproducible **Coiled** software environment + guardrails

> This repo is designed to be cloud-ready. Point it at your S3 bucket and go.

---

## 1) Quickstart

### Prereqs
- AWS/GCP account and credentials on your machine
- Coiled account (`pip install coiled` then `coiled login`)
- Python 3.11 environment: `pip install -r requirements.txt`
- Create a bucket and upload MovieLens data (or your own).

### Configure env
```
cp configs/example.env .env
# edit .env to set AWS region, S3 bucket, prefixes, etc.
```

### Run feature engineering (CPU cluster)
```bash
python src/data_prep.py   --ratings s3://$S3_BUCKET/$S3_DATA_PREFIX/ratings.csv   --movies  s3://$S3_BUCKET/$S3_DATA_PREFIX/movies.csv   --out-features s3://$S3_BUCKET/$S3_OUTPUT_PREFIX/features/   --out-interactions s3://$S3_BUCKET/$S3_OUTPUT_PREFIX/interactions/
```

### Run distributed training (GPU or CPU)
```bash
python src/train.py   --interactions s3://$S3_BUCKET/$S3_OUTPUT_PREFIX/interactions/   --artifacts s3://$S3_BUCKET/$S3_OUTPUT_PREFIX/models/   --gpu 0   --hpo 1
```

### Batch inference
```bash
python src/inference.py   --artifacts s3://$S3_BUCKET/$S3_OUTPUT_PREFIX/models/   --output    s3://$S3_BUCKET/$S3_OUTPUT_PREFIX/recommendations/   --topk 20
```

### Serve demo API
```bash
uvicorn src.api:app --host 0.0.0.0 --port 8000
# GET /recommendations?user_id=42
```

---

## 2) Architecture

1. **Coiled cluster** (ephemeral) spins up in your cloud account.
2. **Dask** distributes ETL/feature work across many workers.
3. **Training**: Launch multiple PyTorch jobs in parallel (one per worker) for HPO, or single job on N GPUs.
4. **Artifacts** stored in S3 (mappings, model weights, recs parquet). Optional **MLflow** tracking.
5. **FastAPI** serves precomputed recs (or uses model for on-demand scoring).

---

## 3) Datasets

Use [MovieLens 25M](https://grouplens.org/datasets/movielens/25m/). Upload `ratings.csv` and `movies.csv` to:
```
s3://<bucket>/<prefix>/ratings.csv
s3://<bucket>/<prefix>/movies.csv
```
You can substitute any (user, item, rating, timestamp) dataset.

---

## 4) Cost controls
- Set max workers and idle timeouts in `coiled.Cluster(...)`.
- Keep compute in the same region as your S3 data.
- Use `cluster.close()` to tear down after each stage.
- Start small; scale out once correctness is verified.

---

## 5) Repo layout
```
scalable-recsys-coiled/
├── configs/
├── notebooks/
├── src/
│   ├── data_prep.py
│   ├── train.py
│   ├── inference.py
│   ├── api.py
│   └── utils.py
├── tests/
├── requirements.txt
└── README.md
```

---

## 6) Notes
- This repo prefers **Python-native scale** over platform engineering.
- Works CPU-only if you don't have GPUs; just pass `--gpu 0` to false or omit.
- For enterprise usage, validate IAM least privilege, VPC egress, and MLflow storage.


---

## 7) MLflow Tracking (optional)
A ready-to-run `docker-compose` lives in `mlflow/`.

```
cd mlflow
cp mlflow.env .env  # or edit mlflow.env directly
./start.sh
# MLflow UI at http://localhost:5000
```

Set in your `.env` for training:
```
MLFLOW_TRACKING_URI=http://localhost:5000
MLFLOW_EXPERIMENT=scalable-recsys
```

The training script will pick up these env vars if present and log metrics/artifacts.

## 8) AWS Guardrails
`infra/terraform` provides an IAM role + S3-scope policy.
Apply it, then ensure Coiled workers assume this role (via instance profile or account config).
Review and tighten per your compliance needs (VPC-only, no public egress, etc.).

## 9) Benchmark Notebook
See `notebooks/00_demo.ipynb` for a small-scale run with timing bars.
Scale the cluster size to observe performance vs cost.
