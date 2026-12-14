FROM ruby:4.0.10-slim AS build
RUN apt-get update && apt-get install -y build-essential libpq-dev libyaml-dev
WORKDIR /app
COPY Gemfile* ./
RUN bundle install && rm -rf /usr/local/bundle/cache
FROM ruby:4.0.10-slim
WORKDIR /app
COPY --from=build /usr/local/bundle /usr/local/bundle
COPY . .
CMD ["sh","-c","bundle exec rake db:migrate db:seed && exec bundle exec puma -b tcp://0.0.0.0:3000"]
