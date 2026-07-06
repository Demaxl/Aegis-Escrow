// Minimal ArbitratorRegistry ABI used to detect arbitrator permissions.
export const arbitratorRegistryAbi = [
  'function isArbitrator(address account) view returns (bool)',
] as const
