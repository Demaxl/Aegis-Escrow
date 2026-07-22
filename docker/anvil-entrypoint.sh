#!/bin/sh
set -eu

DEPLOYER_ADDRESS="${DEPLOYER_ADDRESS:-0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266}"
TREASURY="${TREASURY:-0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266}"
PROTOCOL_FEE_BPS="${PROTOCOL_FEE_BPS:-250}"
DISPUTE_FEE="${DISPUTE_FEE:-10000000000000000}"
RPC_URL="${RPC_URL:-http://127.0.0.1:8545}"

export DEPLOYER_ADDRESS TREASURY PROTOCOL_FEE_BPS DISPUTE_FEE

anvil --host 0.0.0.0 --port 8545 &
ANVIL_PID=$!

cleanup() {
  kill "$ANVIL_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

echo "Waiting for anvil at ${RPC_URL}..."
i=0
while ! cast block-number --rpc-url "$RPC_URL" >/dev/null 2>&1; do
  i=$((i + 1))
  if [ "$i" -ge 60 ]; then
    echo "Timed out waiting for anvil" >&2
    exit 1
  fi
  sleep 0.5
done

echo "Deploying contracts..."
forge script script/Deploy.s.sol:Deploy \
  --rpc-url "$RPC_URL" \
  --broadcast \
  --sender "$DEPLOYER_ADDRESS" \
  --unlocked \
  --skip-simulation

touch /tmp/aegis-contracts-deployed
echo "Contracts deployed."

wait "$ANVIL_PID"
