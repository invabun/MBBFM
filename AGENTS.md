# MBBFM · publishing and site maintenance

Start with [publishing instructions](docs/publishing.md) and the [editorial checklist](docs/skills/operate-mbbfm/SKILL.md). Work on `develop` or a task branch. The [Pages workflow](.github/workflows/pages-deploy.yml) can publish on a push to `main` or a manual run. Confirm approval for that specific release.

| Task | Follow the input to the rendered page | Check |
| --- | --- | --- |
| Article or chapter | Find a title with `git grep -il -F -e 'title fragment' -- _posts`. Follow [post](_includes/maker-post.html), [chapter](_includes/maker-chapter.html) and [archive](_includes/maker-archives.html). | Preserve the public permalink and media. Check [route collisions](_plugins/imported_routes.rb) before renaming imports. |
| Video | [Feed reader](tools/fetch_youtube.py) → `_data/youtube.yml` → [topic or archive choice](_data/maker.yml) → [video list](_includes/maker-videos.html). | Use `--video-id` for one approved public upload. Check the diff for retained history, IDs and artwork. |
| Before You Pay | [Cases](_data/warnings.yml) and [lookup](_data/guide_lookup.yml) feed the [guide](_includes/maker-guide.html). Use the same slug and `case_id` for [Chinese](before-you-pay/school-orders/index.html) and [English](en/before-you-pay/school-orders/index.html). | Check both language links, source dates, fallback text and share images. Verify the guidance with current official sources before changing it. |
| Layout and search | [Page shell](_layouts/maker.html) selects a panel by front matter. [Browser search](assets/maker/site.js) and [styles](assets/maker/site.css) enhance server-rendered links. | Check the [homepage](index.html), topics, articles, archives and 404. Keep personal search terms in the browser. |
| Build and check | Use full history for [metadata](_plugins/search_metadata.rb). Run `bash tools/test.sh` and `bundle exec ruby tools/check_maker.rb _site`. For caching, run `node tools/check_worker.cjs _site`. | Use a disposable `_site/`. Check the sitemap and local destinations. Exclude repository instructions and credentials from published pages. |

## Find and maintain the map

Read [aoci.txt](aoci.txt). Try `git grep -i -F -m 8 -e 'case_id' -- aoci.code.txt`. Prefix each filename with its preceding `===/<repository>/…/===` directory. F gives purpose, R links related files, A lists interfaces and S flags constraints. Open the matching sources and tests. Articles and media stay searchable in Git.

Run `aoci --repo . check` with AOCI 0.2.0-rc13 after edits. For drift use the checkout's MCP `aoci_rules`, `aoci_maintain` and `aoci_update_entry`. Review changes in observed files and scope. Verify again and commit the index and formal baseline with the change. Keep local runtime state outside Git.
