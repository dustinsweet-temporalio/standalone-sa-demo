FROM ruby:3.3-slim

WORKDIR /app

RUN apt-get update -qq \
 && apt-get install -y --no-install-recommends build-essential git \
 && rm -rf /var/lib/apt/lists/*

COPY Gemfile ./
RUN bundle install

COPY app/ ./app/
