import { getAddress, isAddress } from 'ethers'

/** Deduplicate wallet addresses case-insensitively, preserving first-seen checksum form. */
export function uniqueWalletAddresses(addresses: string[]): string[] {
  const seen = new Set<string>()
  const result: string[] = []
  for (const raw of addresses) {
    if (!isAddress(raw)) continue
    const checksummed = getAddress(raw)
    const key = checksummed.toLowerCase()
    if (seen.has(key)) continue
    seen.add(key)
    result.push(checksummed)
  }
  return result
}

/** Normalize and validate an address for grant/revoke forms. Returns null if invalid. */
export function parseWalletAddress(value: string): string | null {
  const trimmed = value.trim()
  if (!isAddress(trimmed)) return null
  return getAddress(trimmed)
}
