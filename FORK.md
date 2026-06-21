# Palmier Pro — TOFU Fork

This fork runs the open-source editor + MCP with a **custom generation backend** instead of Palmier's paid Convex cloud. Upstream improvements from [palmier-io/palmier-pro](https://github.com/palmier-io/palmier-pro) can be merged regularly.

## What's different from upstream

| Area | Upstream | This fork |
|------|----------|-----------|
| Model catalog | Convex `models:list` | Bundled `custom-models.json` or `GET /models` |
| Generation jobs | Convex `generations:*` | `POST/GET /v1/generations/*` on your API |
| Billing / credits | Clerk + Stripe | **Disabled** (`ForkConfig.billingDisabled`) |
| In-app agent | Palmier proxy or BYOK | **Anthropic BYOK only** |
| Editor + MCP | Same | Same (merge from upstream) |

## Fork-only files (safe during upstream merges)

Keep custom logic in these paths — they don't exist upstream:

```
Sources/PalmierPro/Fork/
├── ForkConfig.swift
├── CustomGenerationBackend.swift
├── CustomModelCatalogLoader.swift
└── Resources/custom-models.json
FORK.md
.env.example
```

## Upstream hook points (small diffs)

When merging upstream, resolve conflicts in these files carefully — each has a `ForkConfig` guard:

- `Account/BackendConfig.swift`
- `Account/AccountService.swift`
- `Account/CreditSummaryView.swift`
- `Generation/GenerationBackend.swift`
- `Generation/GenerationService.swift`
- `Generation/Catalog/ModelCatalog.swift`
- `Agent/AgentService.swift`
- `Agent/Panel/AgentPanelView.swift`
- `Settings/AccountPane.swift`
- `Package.swift` (resource copy line)
- `scripts/bundle.sh` (Fonts path fix)

Search for `ForkConfig` after every merge to re-apply any lost guards.

## Git remotes

```bash
git remote add upstream https://github.com/palmier-io/palmier-pro.git   # once
git fetch upstream
git merge upstream/main    # or: git rebase upstream/main
```

Recommended branch layout:

- `main` — your fork's stable branch
- `upstream-sync` — temporary branch for testing merges

## Running locally

```bash
cd ~/Developer/palmier-pro
cp .env.example .env   # edit PALMIER_CUSTOM_BACKEND_URL + keys for your backend

# Dev run (models load from bundle immediately)
swift run

# Full .app bundle
./scripts/dev.sh --no-stream
```

Environment variables (also work without `.env` when exported in shell):

| Variable | Purpose |
|----------|---------|
| `PALMIER_BACKEND_MODE=custom` | Force fork backend (default when no Palmier cloud keys) |
| `PALMIER_CUSTOM_BACKEND_URL` | Base URL for your generation API |
| `ANTHROPIC_API_KEY` | In-app agent + optional env override for BYOK |

## Custom generation API contract

Your backend should implement:

```
GET  /models              → [CatalogEntry]  (optional; app falls back to bundle)
POST /v1/uploads          → { "url": "https://..." }   (Content-Type = file mime)
POST /v1/generations        → { "jobId": "..." }
GET  /v1/generations/:id    → BackendGenerationJob
```

`BackendGenerationJob` shape (matches upstream):

```json
{
  "_id": "job-123",
  "status": "queued|running|succeeded|failed",
  "resultUrls": ["https://..."],
  "errorMessage": null,
  "costCredits": null,
  "completedAt": null
}
```

Map model IDs in `custom-models.json` to your providers:

| Model ID | Suggested provider |
|----------|-------------------|
| `nano-banana-pro` | Google Gemini / Imagen |
| `grok-video` | xAI Grok |
| `seedance-2` | fal.ai / ByteDance |
| `kling-v3` | fal.ai / Kling API |
| `veo3.1-fast` | Google Veo |
| `elevenlabs-tts-v3` | ElevenLabs |
| `mirelo-sfx-v1.5-video-to-audio` | Mirelo or substitute |

## Switching back to official Palmier cloud

Set in `.env` or Info.plist:

```
PALMIER_BACKEND_MODE=palmier
CLERK_PUBLISHABLE_KEY=...
CONVEX_DEPLOYMENT_URL=...
CONVEX_HTTP_URL=...
```

Rebuild with `./scripts/bundle.sh debug --fast` so keys are injected into Info.plist.
