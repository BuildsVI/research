# Research by Javier Iri

Personal research site: papers and notes across crypto, macro, markets, quant and corporate finance, plus protocols and apps with their code.

Built with [Astro](https://astro.build). Static output, deployable on Vercel or GitHub Pages.

## Add a paper
1. Create `src/content/papers/<slug>.md` with this header:
   ```yaml
   ---
   title: "Paper title"
   date: 2026-12-14
   section: macro        # crypto | macro | markets | quant | corporate
   kind: "Research note" # or Paper, Case study…
   summary: "One-sentence abstract."
   tags: [BoJ, Rates]
   pdf: /papers/<slug>.pdf   # optional: put the PDF in public/papers/
   ---
   ```
2. Write the body in Markdown (or leave it short and link the PDF).
3. Commit and push — the site redeploys automatically.

## Add a build
Create `src/content/projects/<slug>.md` (see existing files): tagline, status, chain, stack, `repo`, `demo` and an optional `contracts` list (name, role, address, explorer link).

Set `draft: true` on any entry to hide it, `placeholder: true` to show it as "coming soon".

## Run locally
```bash
npm install
npm run dev      # http://localhost:4321
npm run build    # outputs dist/
```
