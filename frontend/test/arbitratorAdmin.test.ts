import { describe, expect, it } from 'vitest'
import { getAddress } from 'ethers'
import { parseWalletAddress, uniqueWalletAddresses } from '~/utils/arbitratorAdmin'

const A = '0x1111111111111111111111111111111111111111'
const B = '0x2222222222222222222222222222222222222222'

describe('uniqueWalletAddresses', () => {
  it('deduplicates case-insensitively and checksums', () => {
    expect(uniqueWalletAddresses([A.toLowerCase(), A.toUpperCase(), B])).toEqual([
      getAddress(A),
      getAddress(B),
    ])
  })

  it('skips invalid addresses', () => {
    expect(uniqueWalletAddresses(['not-an-address', A, ''])).toEqual([getAddress(A)])
  })
})

describe('parseWalletAddress', () => {
  it('returns checksummed address for valid input', () => {
    expect(parseWalletAddress(`  ${A.toLowerCase()}  `)).toBe(getAddress(A))
  })

  it('returns null for invalid input', () => {
    expect(parseWalletAddress('0x123')).toBeNull()
    expect(parseWalletAddress('')).toBeNull()
  })
})
