FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /app
COPY server/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY server/ .
COPY Question/ /source-questions/
EXPOSE 8000
CMD ["sh", "-c", "python manage.py migrate --fake-initial && python manage.py import_questions && gunicorn config.wsgi:application --bind 0.0.0.0:8000 --workers 2"]

