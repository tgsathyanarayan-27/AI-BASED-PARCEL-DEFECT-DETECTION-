# AI Parcel Defect Detection Pilot

Camera-based conveyor parcel inspection system covering Phases 1–10 of [AI Parcel Defect Detection Project Plan.md](AI%20Parcel%20Defect%20Detection%20Project%20Plan.md).

## Repository Layout

- `docs/` — Phase 1 scope & defect definitions, camera/lighting guide, Phase 3 labeling guide, Phase 9 operator guide & 1-minute rollback, Phase 10 retraining runbook, and system architecture.
- `ml/` — Phase 2–6 & 10 dataset preparation (`clip-level 70/20/10` split, blur/duplicate filter), YOLO training config/launcher, evaluation metrics & PR threshold tuning, ONNX/TensorRT packaging, and drift/override monitoring.
- `pipeline/` — Phase 7 edge inference wrapper, rules engine (`Hole`/`Wet >= 0.80` -> Reject, `Tear`/`Crush` -> Manual review), raw/annotated frame storage + 90-day pruning, MQTT/shadow-mode PLC client, and SQLite offline retry queue.
- `app/` — Phase 8 Flask application (Blueprints, SQLAlchemy, Flask-Login RBAC, CSRF, rate limiting, Flask-SocketIO + SSE `/stream`, protected `/media/*`, and 6-page dark industrial dashboard).
- `deploy/` & `docker-compose.yml` — Gunicorn behind Nginx HTTPS, PostgreSQL, and Mosquitto MQTT.
- `tests/` — Pytest coverage for ML lifecycle, pipeline resilience, RBAC, and all Flask API/page routes.

## Quick Local Run

```powershell
.\.venv\Scripts\python.exe wsgi.py
```

Open [http://127.0.0.1:5000](http://127.0.0.1:5000) and sign in with:
- Operator: `operator` / `operator123`
- Supervisor: `supervisor` / `supervisor123`
- Admin: `admin` / `admin123`

On Live Inspection, upload real parcel photos or enable browser-camera live inspection. The default hybrid mode runs the configured binary parcel classifier plus PatchCore anomaly detection. The binary classifier at `models/parcel_binary.pt` reports damaged/not-damaged for the full image; it does not localize damage. Generic pretrained YOLO weights are not trained to identify parcel damage; for parcel-specific damage boxes, configure `CUSTOM_YOLO_PATH` to a model trained on your parcel/defect labels. Add known-good parcel photos under "PatchCore healthy reference photos" to calibrate the anomaly baseline. Camera access is available on localhost or HTTPS.

## Run Tests

```powershell
.\.venv\Scripts\python.exe -m pytest -v
```
