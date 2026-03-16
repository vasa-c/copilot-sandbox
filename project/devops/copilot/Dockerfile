FROM debian:bookworm-slim

ARG COPILOT_UID=1000
ARG COPILOT_GID=1000

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
    && apt-get install -y \
        bash \
        ca-certificates \
        curl \
        git \
    && rm -rf /var/lib/apt/lists/*

# Install gh CLI from the official GitHub repository.
RUN curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
        | dd of=/usr/share/keyrings/githubcli-archive-keyring.gpg \
    && chmod go+r /usr/share/keyrings/githubcli-archive-keyring.gpg \
    && echo "deb [arch=$(dpkg --print-architecture) signed-by=/usr/share/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
        | tee /etc/apt/sources.list.d/github-cli.list > /dev/null \
    && apt-get update \
    && apt-get install -y gh \
    && rm -rf /var/lib/apt/lists/*

# Install the GitHub Copilot CLI. Running as root installs to /usr/local/bin.
RUN curl -fsSL https://gh.io/copilot-install | bash

# Create the copilot user with the requested UID/GID.
# If either ID is already taken by a system account, that account is renamed
# so the IDs can be reused without removing it from the system.
RUN \
    if getent group "${COPILOT_GID}" > /dev/null 2>&1; then \
        OLD_GROUP=$(getent group "${COPILOT_GID}" | cut -d: -f1); \
        groupmod -n "renamed-${OLD_GROUP}" "${OLD_GROUP}"; \
    fi \
    && if getent passwd "${COPILOT_UID}" > /dev/null 2>&1; then \
        OLD_USER=$(getent passwd "${COPILOT_UID}" | cut -d: -f1); \
        usermod -l "renamed-${OLD_USER}" "${OLD_USER}"; \
    fi \
    && groupadd -g "${COPILOT_GID}" copilot \
    && useradd -u "${COPILOT_UID}" -g "${COPILOT_GID}" -m -s /bin/bash copilot

# Create .copilot dir so the copilot-instructions.md bind mount has a parent.
RUN mkdir -p /home/copilot/.copilot && chown copilot:copilot /home/copilot/.copilot

COPY entrypoint.sh /entrypoint.sh
RUN chmod 755 /entrypoint.sh

USER copilot

WORKDIR /workspace

ENTRYPOINT ["/entrypoint.sh"]
CMD ["copilot"]
