FROM python:3.11-slim

WORKDIR /app

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .
RUN mkdir -p /app/storage

EXPOSE 5000

CMD ["gunicorn", "--worker-class", "gthread", "--threads", "8", "--workers", "1", "--bind", "0.0.0.0:5000", "wsgi:app"]
