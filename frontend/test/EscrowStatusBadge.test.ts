import { describe, expect, it } from 'vitest'
import { mount } from '@vue/test-utils'
import EscrowStatusBadge from '~/components/EscrowStatusBadge.vue'
import { EscrowState } from '~/utils/escrow'

describe('EscrowStatusBadge', () => {
  it('renders the label for a state', () => {
    const wrapper = mount(EscrowStatusBadge, { props: { state: EscrowState.FUNDED } })
    expect(wrapper.text()).toBe('Funded')
  })

  it('applies the state-specific badge classes', () => {
    const wrapper = mount(EscrowStatusBadge, { props: { state: EscrowState.COMPLETED } })
    expect(wrapper.classes()).toContain('text-emerald-300')
  })

  it('renders a completed label', () => {
    const wrapper = mount(EscrowStatusBadge, { props: { state: EscrowState.DISPUTED } })
    expect(wrapper.text()).toBe('Disputed')
    expect(wrapper.classes()).toContain('text-rose-300')
  })
})
