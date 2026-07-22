FROM ghcr.io/foundry-rs/foundry:latest

# Base image uses ENTRYPOINT ["/bin/sh", "-c"], which only passes CMD[0] to sh and
# drops anvil flags like --host. Override so port publishing works from the host.
USER root
WORKDIR /contracts

COPY --chown=foundry:foundry contracts/foundry.toml contracts/remappings.txt contracts/foundry.lock ./
COPY --chown=foundry:foundry contracts/src ./src
COPY --chown=foundry:foundry contracts/script ./script
COPY --chown=foundry:foundry contracts/lib ./lib
COPY --chmod=755 docker/anvil-entrypoint.sh /usr/local/bin/anvil-entrypoint.sh

RUN chown -R foundry:foundry /contracts

# Build as the runtime user so the solc compiler is cached in the image
# (/home/foundry/.svm) instead of being re-downloaded on every container start.
USER foundry
RUN forge build

EXPOSE 8545

ENTRYPOINT ["/usr/local/bin/anvil-entrypoint.sh"]
