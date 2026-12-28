import { defineCollection, z } from 'astro:content';
import { glob } from 'astro/loaders';

const sections = ['crypto', 'macro', 'markets', 'tech'] as const;

const papers = defineCollection({
  loader: glob({ pattern: '**/*.md', base: './src/content/papers' }),
  schema: z.object({
    title: z.string(),
    date: z.coerce.date(),
    section: z.enum(sections),
    summary: z.string(),
    tags: z.array(z.string()).default([]),
    pdf: z.string().optional(),          // e.g. /papers/boj-ycc.pdf (put the file in public/papers)
  
    placeholder: z.boolean().default(false), // true = shown as "coming soon"
    draft: z.boolean().default(false),       // true = hidden from the site
  }),
});

const projects = defineCollection({
  loader: glob({ pattern: '**/*.md', base: './src/content/projects' }),
  schema: z.object({
    title: z.string(),
    tagline: z.string(),
    section: z.enum(sections),
    status: z.string(),
    order: z.number().default(99),
    stack: z.array(z.string()).default([]),
    chain: z.string().optional(),
    repo: z.string().optional(),
    repos: z.array(z.object({ label: z.string(), name: z.string() })).default([]),
    demo: z.string().optional(),
    archive: z.string().optional(),
    contracts: z.array(z.object({ name: z.string(), role: z.string(), address: z.string().optional(), explorer: z.string().optional() })).default([]),
    draft: z.boolean().default(false),
  }),
});

export const collections = { papers, projects };
