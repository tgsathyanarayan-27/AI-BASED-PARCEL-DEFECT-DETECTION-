# AI Parcel Defect Detection: Project Plan

Dec 7, 2026 · @sathya

## Project summary

This project builds a camera-based system that inspects every parcel on a conveyor, finds physical damage with a computer-vision model, and shows the results to operators in a Flask web dashboard. The target is a working pilot on one sorting line in about 20 weeks, with every flagged parcel routed to a reject lane or a manual-review bay.

**Problem.** Manual inspection misses damaged parcels at conveyor speed, which causes customer claims, returns and rework.

**Solution.** Cameras capture each parcel, an object-detection model (YOLO family) marks defects with a class and confidence, and a rules engine turns the result into Accept, Manual review or Reject. The dashboard plays back clips, lists the latest detections and reports defect trends.

**Users.** Line operators (live view and alerts), shift supervisors (review and reports), administrators (users, cameras, thresholds).

## Defect classes, requirements and success metrics

The pilot detects four defect classes and must meet the targets below before it goes live. Targets are starting values; confirm them with the line owner in Phase 1.

| Defect class | What it looks like | Typical cause | Default action |
| --- | --- | --- | --- |
| Hole | Dark opening in the carton face | Forklift or sharp object | Reject |
| Wet | Dark, soft, discolored patch | Rain, leaks, condensation | Reject |
| Tear | Split along an edge or flap | Overstuffing, rough handling | Manual review |
| Crush | Dented or collapsed corner or side | Stacking, drops | Manual review |

| Metric | Target | How it is measured |
| --- | --- | --- |
| Recall (defects found) | 95% or higher | Held-out test set and a 2-week shadow run |
| Precision (alerts that are real) | 90% or higher | Same as above |
| mAP@0.5 | 0.90 or higher | Test set, all classes |
| Latency per frame | 50 ms or less | Measured on the production device |
| Throughput | 1 parcel per second per camera | Line speed test |
| Dashboard update delay | 2 seconds or less | Event to screen |
| System uptime | 99% during shifts | Monitoring logs |

**Non-functional needs.** Works under factory lighting changes, keeps working when the network drops (edge inference), stores images for 90 days, and limits access by role.

## System architecture and tech stack

[embedded content: system architecture · 3 zones, 8 components]

A parcel is photographed, the model finds defects on the edge computer, the rules turn the result into a decision, and the result goes both to the reject gate and to the server that feeds the dashboard. Retraining (Phase 10) delivers new model versions to the inference step.

| Layer | Choice | Reason |
| --- | --- | --- |
| Capture | OpenCV, camera SDK | Direct control of exposure and trigger |
| Model | PyTorch, Ultralytics YOLO | Fast to train, easy to export |
| Edge runtime | ONNX, TensorRT | Low latency on the GPU |
| Backend | Flask, SQLAlchemy, Flask-SocketIO, Gunicorn | Simple, well known, live events |
| Data | PostgreSQL, S3-compatible or local image storage | Records plus 90-day images |
| Front end | HTML, CSS, JavaScript (existing dashboard design) | No build step to maintain |
| Experiments and data | Weights & Biases or MLflow, DVC or Roboflow versions | Every result can be traced |
| Line link | MQTT or OPC UA | Standard in factory control |
| Deployment | Docker Compose, Nginx, HTTPS | One-command install and update |

## Phase 1: Planning and hardware setup (weeks 1-2)

This phase fixes the scope, the defect list and the camera setup, so later phases do not change direction.

- Walk the line with the operations team; record belt speed, parcel sizes, lighting and available space.
- Agree the defect classes, targets and the action for each class (see requirements above).
- Choose hardware: 2 to 3 industrial cameras (1080p, global shutter, 30 fps or higher), a diffuse LED light bar, a trigger sensor, and an edge computer (NVIDIA Jetson Orin or a PC with an RTX GPU).
- Mount the cameras: one top view, one side view, one close-up at the reject point. Fix the exposure so frames are not blurred at belt speed.
- Set up the repository, a ticket board, data storage and a naming convention for clips and images.

**Exit criteria:** signed scope document, cameras producing clean frames at line speed, and a project repository running.

## Phase 2: Data collection (weeks 3-5)

The model is only as good as its images, so collect real parcels under real conditions. Aim for at least 1,000 images per defect class and 3,000 images of good parcels.

- Record video on the live line across shifts, lighting changes and parcel types (boxes, polybags, tape, labels).
- Stage extra damage by safely creating holes, tears, wet patches and crushes on spare parcels, so rare classes are covered.
- Extract frames (1 to 3 per second) and remove blurred and near-duplicate frames.
- Add public data (for example Roboflow Universe or Kaggle damaged-package sets) only as a supplement, and mark its source.
- Keep a data log: date, camera, shift, lighting and parcel type for each batch.

**Exit criteria:** at least 8,000 usable images with a balanced class mix and a documented data log.

## Phase 3: Annotation and dataset preparation (weeks 5-7)

Label every defect with a bounding box and class, then split the data so the test results can be trusted.

- Annotate in Roboflow, CVAT or Label Studio. Write a one-page labeling guide with example images for each class and for edge cases such as a small crease versus a tear.
- Have a second person review 10% of labels; target agreement of 90% or higher.
- Split by clip, not by frame, to avoid near-identical images in train and test: 70% train, 20% validation, 10% test.
- Augment the training set only: brightness and contrast, blur, rotation up to 15 degrees, flip, mosaic, and random noise.
- Export in YOLO format and version the dataset (DVC or Roboflow versions).

**Exit criteria:** a versioned dataset with the 70/20/10 split, a labeling guide, and label agreement of 90% or higher.

## Phase 4: Model selection and training (weeks 7-10)

Start with a small pretrained detector, get a baseline, then improve it with data rather than with bigger models.

| Option | Strength | Trade-off | Use when |
| --- | --- | --- | --- |
| YOLO small (v8s / v11s) | Fast, easy to train and export | Slightly lower accuracy on tiny defects | Default for the pilot |
| YOLO medium (v8m / v11m) | Higher accuracy | About 2x slower | Edge device has headroom |
| RT-DETR | Strong on crowded scenes | Heavier to train | Many small defects per parcel |
| Anomaly model (PatchCore) | Needs no defect labels | Gives no defect class | Rare, unknown defect types |

- Train on pretrained COCO weights at 640 px, 100 epochs, early stopping, with the validation set for model choice.
- Track every run (Weights & Biases or MLflow): dataset version, settings, metrics and weights.
- Tune only what matters: image size, learning rate, augmentation strength and class weights for rare classes.
- Run error analysis after each run: look at the false positives and misses, then fix labels or add data.

**Exit criteria:** a trained model that reaches mAP@0.5 of 0.85 or higher on validation, with all runs tracked.

## Phase 5: Evaluation and testing (weeks 10-11)

This phase proves the model meets the targets on data it has never seen, and finds where it fails.

- Score the untouched test set: precision, recall, F1 and mAP per class, plus a confusion matrix.
- Choose the confidence threshold per class from the precision-recall curve. Favor recall for Hole and Wet, where a missed defect costs the most.
- Test hard cases: low light, glare, motion blur, dirty lenses, tape and label shadows, parcels in polybags.
- Run a shadow test of 1 to 2 weeks on the live line: the model predicts, operators keep working as normal, and every disagreement is reviewed.
- Log false positives and misses as new training data.

**Exit criteria:** recall 95% or higher and precision 90% or higher on the test set, confirmed by the shadow run.

## Phase 6: Optimization and export (weeks 11-12)

Make the model fast enough for the line without losing accuracy.

- Export the best weights to ONNX, then to TensorRT with FP16 (or INT8 with a calibration set) for the edge GPU.
- Benchmark on the production device: latency per frame, frames per second, memory and temperature after a 1-hour run.
- Compare accuracy before and after export; accept a drop of 1 point of mAP or less.
- Package the model with its version, class list, thresholds and the dataset version it was trained on.

**Exit criteria:** inference of 50 ms per frame or less on the edge device, with accuracy within 1 point of the original.

## Phase 7: Backend and real-time pipeline (weeks 12-14)

Connect cameras, model, decision rules and storage into one service that runs without a person watching it.

- Capture frames with OpenCV or the camera SDK, triggered by the parcel sensor so each parcel gets its own ID (for example PK-48213).
- Run inference, then apply the rules: any Hole or Wet at 0.80 confidence or higher means Reject; Tear or Crush means Manual review; otherwise Accept.
- Save the annotated image, the raw frame, defect list, confidence, camera and timestamp. Use PostgreSQL for records and local disk or S3-style storage for images.
- Send the result to the line controller (PLC or reject-gate signal) over MQTT or OPC UA, and push live events to the dashboard with WebSockets.
- Add retries and a local queue so no result is lost when the network drops.

**Exit criteria:** a parcel passes the camera and its result reaches the database, the dashboard and the reject gate within 2 seconds.

## Phase 8: Flask web application (weeks 14-17)

The web app is where operators and supervisors use the system. The front-end layout is already designed (dark dashboard with a navigation rail, three camera views with bounding boxes, playback timeline, latest-detections strip and summary cards); this phase connects it to real data.

| Page | Who uses it | What it does |
| --- | --- | --- |
| Live inspection | Operators | Camera feeds with boxes, Accept / Review / Reject result, latest detections |
| Detection history | Supervisors | Search and filter by date, class, camera, result; open any parcel |
| Performance reports | Supervisors | Defect rate, class mix, trend by shift, export to CSV |
| User management | Admins | Create users, set roles (operator, supervisor, admin) |
| System config | Admins | Cameras, thresholds per class, storage period |
| Settings | All | Profile, theme, alert sounds |

**Backend routes.** `GET /api/detections` (list and filter), `GET /api/detections/<id>` (one parcel with images), `GET /api/stats` (KPIs and class mix), `POST /api/review/<id>` (supervisor decision), `POST /api/config` (thresholds), and a WebSocket or Server-Sent Events stream at `/stream` for live updates.

- Use Flask with Blueprints, SQLAlchemy, Flask-Login for sessions and role checks, and Flask-SocketIO for live events.
- Replace the sample `D` array in `script.js` with a fetch to `/api/detections`; serve video clips and thumbnails from protected routes.
- Add input validation, CSRF protection, password hashing and rate limits.
- Write tests for each route (pytest) and one browser test per page (Playwright).

**Exit criteria:** all six pages work on live data, roles are enforced, and the route tests pass.

## Phase 9: Deployment and integration (weeks 17-19)

Move from the lab to the line in a controlled way.

- Package the inference service, Flask app and database with Docker Compose; run Gunicorn behind Nginx with HTTPS.
- Install the edge computer, cameras and lights on the line; set up a UPS and automatic restart after power loss.
- Run an on-site acceptance test: 500 parcels with known defects, checked against the targets.
- Run in shadow mode for 1 week, then switch on reject-gate control for one shift, then for all shifts.
- Train operators and supervisors (a 1-page guide and a 30-minute session) and agree who responds to each alert.
- Prepare a rollback: a switch that returns the line to manual inspection within 1 minute.

**Exit criteria:** acceptance test passed, operators trained, and the system controlling the reject gate on all shifts.

## Phase 10: Monitoring and retraining (week 20 onward)

A model drifts when parcels, lighting or cameras change, so plan its upkeep from the start.

- Watch system health: camera status, frame rate, latency, disk space and service uptime, with alerts to the on-call person.
- Watch model health: weekly defect rate, average confidence and the share of operator overrides. A sudden change means drift or a dirty lens.
- Collect every operator override and low-confidence frame as a retraining candidate; label them weekly.
- Retrain monthly or when recall drops below 93%; test the new model in shadow mode before it replaces the old one.
- Keep model, dataset and code versions linked so any result can be traced and rolled back.
- Review the numbers with the line owner each month and update thresholds.

## Timeline

[embedded content: project timeline · 10 phases, 1 milestone]

Phases overlap by about a week so that labeling starts while collection ends, and the web app is built while the backend is finished. Phase 10 continues after the four weeks drawn.

## Team, budget, risks and deliverables

**Team.** Five roles cover the project; one person can hold more than one role in a small team.

| Role | Responsibility | Phases |
| --- | --- | --- |
| Project lead | Scope, schedule, line-owner contact | All |
| ML engineer | Data, training, evaluation, export | 2 to 6, 10 |
| Backend and web developer | Pipeline, Flask app, database | 7 to 9 |
| Hardware and integration engineer | Cameras, lights, PLC link, install | 1, 9 |
| Labelers and line operators | Annotation, review, feedback | 3, 5, 9, 10 |

**Budget.** Cost depends on region and supplier. Request quotes for these items before approval: cameras and lenses (2 to 3 units), lighting, edge computer with GPU, sensor and cabling, server or cloud hosting, labeling tool licenses, and engineer time. Engineer time is usually the largest line.

| Risk | Likelihood | Effect | Response |
| --- | --- | --- | --- |
| Too few examples of a rare defect | High | Low recall for that class | Stage damage on spare parcels; add class weights; collect for longer |
| Lighting changes cause false alerts | Medium | Precision drops | Enclose the camera area; add a light bar; train on varied lighting |
| Model too slow on the edge device | Medium | Missed parcels | Use a smaller model, FP16 or INT8, lower image size |
| Operators ignore or distrust alerts | Medium | System not used | Shadow mode first; show confidence; collect overrides |
| Line stops during install | Low | Lost throughput | Install in planned downtime; keep a manual fallback |
| Model drift after go-live | High | Accuracy declines | Monthly retraining and weekly drift checks |

**Deliverables checklist.**

- [ ] Signed scope document and defect definitions
- [ ] Camera and lighting setup, documented
- [ ] Versioned dataset with labeling guide
- [ ] Trained model with experiment records
- [ ] Evaluation report with the shadow-run results
- [ ] Optimized edge model (TensorRT) and benchmark
- [ ] Inference and decision service with PLC link
- [ ] Flask web app with six pages and role-based access
- [ ] Docker deployment and rollback procedure
- [ ] Operator guide and training session
- [ ] Monitoring dashboard and a retraining runbook
