# Maintaining mbbfm.live

This is Bruce's personal Jekyll site. GitHub Pages builds the main branch with the existing Build and Deploy workflow. Check the Pages deployment for the commit you meant to ship. The shared footer uses `social.email` in `_config.yml`.

## Add a public video

1. Bruce chooses the topic and publishes the video on YouTube himself. Prepare the website entry locally until it appears on [Bruce's public channel](https://www.youtube.com/@MBBFM). Keep private, unlisted and unpublished work out of the site and its Git history.
2. Run `python tools/fetch_youtube.py --video-id VIDEO_ID` with the exact ID and Python 3.9 or later. The command checks the channel and stops without writing if it cannot find that ID in the public feed. The feed has a limited window. For older public videos, verify the listing directly on the channel. Omit the option only for a full refresh of recent public uploads. Review the diff in `_data/youtube.yml`. Remove withdrawn entries manually. Views are snapshots and are not displayed as live statistics.
3. In `_data/maker.yml`, give each new public ID a topic or put it in `archive_only` to keep it out of the personal site's video selection. Older production work stays in the feed history. The optional homepage picks have their own artwork and short headline. Each pick must be in the visible selection.
4. To add a guide, check the official sources and the event, jurisdiction and date. Add a bilingual entry to `_data/warnings.yml` and a matching `before-you-pay/<slug>/index.html`. The slug, case ID and pick's guide key must agree. Keep the direct answer, practical steps, scenario disclaimer and links readable without JavaScript.
5. Reuse a suitable share image or create a 1200 × 630 image and set `image` in the page front matter. The illustrations are local SVGs under `assets/maker/`. The optional `node tools/share_cards.cjs` command regenerates the committed previews with `@napi-rs/canvas` and a Simplified Chinese font. The production build needs neither Node nor a system font.

### Before You Pay in two languages

Use the same slug in `before-you-pay/<slug>/index.html`, `en/before-you-pay/<slug>/index.html` and the keys of `_data/warnings.yml` and `_data/guide_lookup.yml`. Give the English page its own natural title, description and image alt text. Set `lang: en` and reuse the checked video ID. The shared layout sets the canonical URL, language alternatives and breadcrumbs. The earlier Chinese URLs and their `#english` anchors remain valid.

Keep the immediate answer, three checks, call script, case boundaries and source links in the rendered HTML. In the lookup data, add one real follow-up question and answer in both languages, source labels in the same order as the links, search terms used by readers and related public guide slugs. Use only relevant synonyms. The search runs locally and has no analytics or query URL. Check a realistic question in each target language and try an unrelated search too. Copying a sample only places that sample on the reader’s clipboard.

## Maintain the journal

- Keep existing filenames, dates and public permalinks. Use a unique slug for every new post. Use Kuala Lumpur time for publication dates.
- Ordinary posts inherit the Maker layout, blog section and post panel from `_config.yml`. Chapters use the chapter panel. Tags, the timeline, pagination and the error page all use the same header and footer. Add new sections through `_layouts/maker.html` and keep shared styles in `assets/maker/site.css`.
- The `journal` map in `_data/maker.yml` lists personal accounts by existing permalink with a short link label. They appear separately below the help section on the safety page. Use this list for historical context only. Current guides and verified sources stay in `_data/warnings.yml`.
- Journal search uses the rendered list by default. Selecting 同时搜索正文 loads the existing static `/assets/js/data/search.json` once per page. Searches and excerpts run in the browser. Verify that searching by title still works when the index is unavailable.
- Standalone journal posts are separate from the YouTube workflow. The site does not poll Blogger. For an existing article, compare the original public URL and Blogger ID before importing. The bulk importer creates numbered duplicates when run over an existing archive. For a continuing series, use the two June 2026 chapters as an example and retain the original paragraph order.
- Blogger reused slugs. `_plugins/imported_routes.rb` keeps the previous public article at each affected URL and gives the other entries a dated URL. Do not change the ownership map when adding new articles.
- `_plugins/imported_markup.rb` repairs legacy markup at build time. It removes pasted styles, preserves emphasis, replaces obsolete Flash players and upgrades insecure asset URLs. It resolves Blogger article links by month and slug after the public routes are assigned. Check ambiguous links against their original titles before adding exceptions. Check external links separately. A secure URL does not establish that a third-party site still hosts an old resource.

## Verify and deploy

The site overrides the theme's offline worker in `assets/js/dist/sw.min.js`. Keep its deployed path at `/sw.min.js` so earlier visitors receive the update. It checks the network before serving offline pages. When changing the maker CSS or JavaScript, increment `maker_asset_version` in `_config.yml`.

Use a task branch and Ruby 3.3 with Bundler. Run the following commands in the repository root.

```sh
bundle install
bash tools/test.sh
bundle exec ruby tools/check_maker.rb _site
```

When working on the offline cache, also run `node tools/check_worker.cjs _site` with Node 18 or later. The test simulates online and disconnected readers without changing a browser profile.

The test script recreates the generated `_site` directory. Run `bash tools/run.sh` for a local preview. Test on a phone-sized viewport and a desktop. Open a post, a featured video and both languages of each new guide. Check the email and copy buttons. Inspect the staged diff, especially video IDs and external URLs.

After the authorized release, verify the workflow and [live site](https://mbbfm.live/) including a deep link and the HTTPS redirect. To undo a release, revert the corresponding content commit on the current branch and deploy the revert. Do not reset the branch or remove the custom domain.

## Search discovery

Keep the public Google verification tag in `_config.yml`. Check the [HTTPS property](https://search.google.com/search-console?resource_id=https%3A%2F%2Fmbbfm.live%2F) for page indexing and actual search queries. Submit the [sitemap](https://mbbfm.live/sitemap.xml) once. Google can reread it as the site changes. Use URL inspection for a few important pages, not the entire archive.

Build from full Git history. The search metadata hook uses the site files and the two guide pages to date changes. When substantially revising an existing guide only in shared data, update `last_modified_at` on the affected language pages with the actual edit time, including the time zone. Remove a stale manual override when the page changes again. Do not reset dates for a deployment.

On main, Pages checks that the sitemap matches the indexable pages. It builds the IndexNow proof from the repository secret `MBBFM_INDEXNOW_KEY` and compares new and updated URLs with the previous live sitemap. After deployment it checks the public sitemap and proof before notifying IndexNow. Keep the proof value out of Git and logs. Check the notification step for HTTP 200 (received) or 202 (received pending key verification). Neither guarantees indexing. A notification failure does not roll back the site.
