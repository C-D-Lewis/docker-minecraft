FROM debian:bookworm-slim AS platform

ARG ON_AWS=false
ARG JAVA_VERSION

RUN apt update && apt install -y --no-install-recommends \
    curl \
    jq \
    ca-certificates \
  && rm -rf /var/lib/apt/lists/*

# Install java version specified in config.json
ADD ./scripts/util/install-platform-java.sh .
RUN ./install-platform-java.sh "$JAVA_VERSION"
RUN java --version || (echo "java was not found" && false)

RUN if [ "$ON_AWS" = "true" ]; then \
  # Install python3 for healthcheck server and AWS CLI
  apt update && apt install -y --no-install-recommends \
    python3 \
    python3-pip \
    unzip \
    zip \
  && python3 --version || (echo "python3 was not found" && false) && \
  pip3 install --no-cache-dir awscli --break-system-packages && \
  aws --version || (echo "aws was not found" && false) && \
  rm -rf /var/lib/apt/lists/*; \
fi

# Note: not truly multi-stage build yet

################################################################

FROM platform

ARG SERVER_NAME
RUN test -n "$SERVER_NAME" || (echo "SERVER_NAME not set" && false)

WORKDIR /server

# Copy server-specific config first
COPY ./servers/${SERVER_NAME}/config.json .

# Download required minecraft server
COPY ./scripts/fetch-server-jar.sh .
RUN ./fetch-server-jar.sh

# Copy other scripts
COPY ./scripts ./scripts

# Copy all server-specific files the MC server expects to root dir
# For PaperMC, this also copies the 'config' dir
COPY ./servers/${SERVER_NAME} .

# Copy config dir in places some scripts expect it
COPY ./servers/${SERVER_NAME} ./servers/${SERVER_NAME}/

# Remove server/*/plugins - mounted copies should be used instead
RUN rm -rf ./plugins

CMD ["/server/scripts/start.sh"]
