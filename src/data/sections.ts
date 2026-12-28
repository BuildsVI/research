export const SECTIONS = [
  { id: 'crypto',    name: 'Crypto & DeFi',               blurb: 'Protocol design, on-chain mechanics, token economics and digital-asset markets.' },
  { id: 'macro',     name: 'Macro & Rates',               blurb: 'Central banks, interest rates, inflation and the global liquidity cycle.' },
  { id: 'markets',   name: 'Fixed Income & Markets',      blurb: 'Sovereign curves, credit, volatility and cross-asset positioning.' },
  { id: 'tech',      name: 'AI, Quantum & Technology',    blurb: 'How AI, quantum computing and cryptography change risk, infrastructure and business models.' },
] as const;
export type SectionId = typeof SECTIONS[number]['id'];
export const sectionName = (id: string) => SECTIONS.find(s => s.id === id)?.name ?? id;
