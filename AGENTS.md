# MBBFM · Jekyll publishing

Read the [editorial guide](docs/skills/operate-mbbfm/SKILL.md). Locate the article or template before opening content.

| Task | Source | Check |
| --- | --- | --- |
| Article | `_posts/YYYY-MM-DD-slug.md` → [blog tab](_tabs/blog.md), [archive](_tabs/archives.md) and [tags](_tabs/tags.md) | Find a title with `git grep -il -F -e 'title fragment' -- _posts`. Preserve the public permalink and check linked media. |
| Video | [Feed generator](tools/fetch_youtube.py) → `_data/youtube.yml` → [video tab](_tabs/youtube.md) | The generator rewrites the listing. Check removed items and duplicates before accepting. |
| Layout | [Home](index.html), [sidebar](_includes/sidebar.html) and [site configuration](_config.yml) | Verify the listing and the destination in the generated site. Keep repository instructions out of published files. |
| Validation | [Local check](tools/test.sh) and [Pages workflow](.github/workflows/pages-deploy.yml) | `bash tools/test.sh` builds and checks internal links. Changes to `main` and manual workflow dispatch can publish the site. |

The map covers site code and editorial tooling. Articles and media stay searchable in Git. The generated feed is observed and `_site/` is disposable.

## Find and maintain the map

Start with [aoci.txt](aoci.txt). Try `git grep -i -F -m 8 -e 'youtube' -- aoci.code.txt`. Prefix each filename with its preceding `===/<repository>/…/===` directory. F gives purpose, R links related files, A lists interfaces and S flags constraints. Confirm the source and its tests in this revision.

Run `aoci --repo . check` with AOCI 0.2.0-rc13 after edits. Use the checkout's MCP `aoci_rules`, `aoci_maintain` and `aoci_update_entry` for drift. Review scope or observed files when requested. Verify again and commit the index and formal baseline alongside the source. Keep host paths and local runtime state out of Git.
