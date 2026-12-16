---
name: operate-mbbfm
description: Prepare and verify an MBBFM article, YouTube listing or site-content update in the Jekyll repository.
---

# Operate MBBFM

MBBFM is the publication at the URL in [_config.yml](../../../_config.yml). Its checked-in application exposes no MCP tools or database-write API. Start with the [publishing guide](../../publishing.md) for current editorial inputs, public links and release checks. Use Git for editorial input and Jekyll for preview.

## Prepare the requested change

- **Article** — obtain the approved title, publication date, body, and any supplied tags or assets. Locate the existing entry under `_posts/` before editing. For a new article, use `_posts/YYYY-MM-DD-slug.md` with YAML `title` and `date`. Follow a nearby published article for optional tags. Preserve the filename and existing public permalink on ordinary edits. Use sanctioned public content only.
- **YouTube listing** — after an authorized public upload use `python tools/fetch_youtube.py --video-id VIDEO_ID`. The [reader](../../../tools/fetch_youtube.py) checks the channel feed and merges the item into [_data/youtube.yml](../../../_data/youtube.yml). Review the exact ID and artwork. Assign the ID to a topic or `archive_only` in [maker.yml](../../../_data/maker.yml). Check the [public listing](../../../_includes/maker-videos.html) and featured cards. Keep private and unlisted material out of the repository.
- **Bilingual guide** — for each case keep the [case data](../../../_data/warnings.yml), [search and translation data](../../../_data/guide_lookup.yml) and both language paths in sync. Follow the examples in the publishing guide. Confirm sources and dates before changing advice. For data-only revisions maintain the correct `last_modified_at` on both pages.
- **Blog archive import** — [tools/import_blogspot.py](../../../tools/import_blogspot.py) imports a whole external feed. Run bulk imports only for that explicit task in a clean task branch, then review the changed post and asset paths.

The public editorial source lives in Git. Generated `_site/` is replaceable. Private business records and backups belong in their owning system. A site edit needs no database connection.

## Preview and verify

From a full-history development checkout use Ruby 3.3 (as in CI), Bundler and `bundle install`. Run `bash tools/test.sh` to build and check internal links. This script recreates the generated `_site/` directory. Run `bundle exec ruby tools/check_maker.rb _site` for the sitemap and page checks. Test offline behavior with `node tools/check_worker.cjs _site` after worker changes. Run `bash tools/run.sh` for a local browser preview. For an article, follow it from the listing to its permalink, check title/date, body and assets. For a video, verify the intended tile and its destination. External destinations are outside the internal link check.

Use `develop` for integration and a task branch for proposed changes. The [Pages workflow](../../../.github/workflows/pages-deploy.yml) builds and deploys on pushes to `main` or manual dispatch. The owner's production decision covers that publish step. Before an approved release identify the previous deployed commit, domain and rollback target. After release verify the same page and assets in the browser. Record the tested commit, environment and result and distinguish preview from publication.

When inputs, generator or publish triggers change, update this skill in the same change. README, `docs/`, `AGENTS.md` and the AOCI files are excluded from site generation by the current Jekyll configuration.
