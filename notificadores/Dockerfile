FROM mcr.microsoft.com/playwright/python:v1.40.0-jammy AS builder

WORKDIR /build

COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt


FROM mcr.microsoft.com/playwright/python:v1.40.0-jammy AS runtime

WORKDIR /app

# Copiamos los paquetes de python instalados en el stage anterior
COPY --from=builder /install /usr/local
COPY . .

CMD ["python", "worker.py"]