# TinyMCE (used by the FeinCMS rich-text editor in the admin) is served from
# static/node_modules, which .dockerignore excludes. Install it here and copy
# it into the image so collectstatic picks it up.
FROM node:20-slim AS tinymce
WORKDIR /build
RUN npm install --no-save --no-package-lock tinymce@4.9.11

FROM python:2.7-slim

# python:2.7-slim is Debian Buster (EOL June 2024); repos moved to archive
RUN echo 'Acquire::Check-Valid-Until "false";' > /etc/apt/apt.conf.d/10archive \
    && printf 'deb http://archive.debian.org/debian buster main\ndeb http://archive.debian.org/debian-security buster/updates main\n' \
       > /etc/apt/sources.list \
    && apt-get update && apt-get install -y --no-install-recommends \
    binutils \
    g++ \
    gcc \
    gdal-bin \
    git \
    cron \
    libgdal-dev \
    libgeos-dev \
    libjpeg-dev \
    libpq-dev \
    libproj-dev \
    libxml2-dev \
    libxslt1-dev \
    zlib1g-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements/ requirements/
# Install Django first — some packages (django-monitor) import it in setup.py.
# Build psycopg2 from source to avoid manylinux wheel glibc symbol conflicts.
RUN pip install --no-cache-dir Django==1.11.8 \
    && pip install --no-cache-dir --no-binary psycopg2 psycopg2==2.8.6

ARG REQUIREMENTS=local.txt
RUN pip install --no-cache-dir \
    -r requirements/base.txt \
    -r requirements/${REQUIREMENTS}
# django-appconf 0.6.0 references django.utils.importlib which was removed in
# Django 1.9; Python 2.7 has a standard-library importlib so the fix is safe.
RUN sed -i 's/from django.utils.importlib import import_module/from importlib import import_module/' \
    /usr/local/lib/python2.7/site-packages/appconf/utils.py

COPY . .
COPY --from=tinymce /build/node_modules/tinymce nycharealtalk/static/node_modules/tinymce

WORKDIR /app/nycharealtalk

ENV DJANGO_SETTINGS_MODULE=nycharealtalk.settings.local

CMD ["python", "manage.py", "runserver", "0.0.0.0:8000"]
