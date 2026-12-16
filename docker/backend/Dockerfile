FROM maven:3.9.15-eclipse-temurin-21-noble

RUN apt-get update \
    && apt-get install -y --no-install-recommends curl util-linux \
    && rm -rf /var/lib/apt/lists/*

COPY entrypoint.sh /usr/local/bin/fluidweb-dev-entrypoint
RUN chmod 0755 /usr/local/bin/fluidweb-dev-entrypoint
WORKDIR /app
ENTRYPOINT ["/usr/local/bin/fluidweb-dev-entrypoint"]
CMD ["mvn", "-B", "-Dmaven.repo.local=/cache/repository", "liberty:dev", "-DserverStartTimeout=240"]
