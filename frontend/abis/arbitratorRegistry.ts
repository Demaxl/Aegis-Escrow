// ArbitratorRegistry ABI for admin management and permission checks.
export const arbitratorRegistryAbi = [
  'function isArbitrator(address account) view returns (bool)',
  'function hasRole(bytes32 role, address account) view returns (bool)',
  'function DEFAULT_ADMIN_ROLE() view returns (bytes32)',
  'function ARBITRATOR_ROLE() view returns (bytes32)',
  'function grantArbitrator(address arbitrator)',
  'function revokeArbitrator(address arbitrator)',
  'event ArbitratorGranted(address indexed arbitrator, address indexed admin)',
  'event ArbitratorRevoked(address indexed arbitrator, address indexed admin)',
] as const
