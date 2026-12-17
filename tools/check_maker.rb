# frozen_string_literal: true

# Offline semantic checks complement html-proofer. Run after a production build.
require "nokogiri"
require "yaml"
require "uri"
require "pathname"
require "json"

root = Pathname.new(ARGV.fetch(0, "_site")).expand_path
load_data = ->(file) { YAML.safe_load_file("_data/#{file}.yml") }
videos = load_data.call("youtube")
maker = load_data.call("maker")
warnings = load_data.call("warnings")
ids = videos.map { |item| item.fetch("id") }
abort "Duplicate video ID" unless ids == ids.uniq
videos.each do |v|
  id = v.fetch("id")
  allowed = ["https://www.youtube.com/shorts/#{id}", "https://www.youtube.com/watch?v=#{id}"]
  abort "Unexpected video link" unless id.match?(/\A[\w-]{11}\z/) && allowed.include?(v.fetch("url"))
end

page = lambda do |url|
  doc = Nokogiri::HTML5.parse((root + url.delete_prefix("/") + "index.html").read(encoding: "UTF-8"))
  canonical = doc.at_css('link[rel="canonical"]')&.[]("href")
  abort "Wrong canonical URL on #{url}" unless canonical == "https://mbbfm.live#{url}"
  abort "Missing contact on #{url}" unless doc.at_css('#contact a[href^="mailto:"]')
  image = doc.at_css('meta[property="og:image"]')&.[]("content")
  abort "Missing share image on #{url}" unless image && (root + URI(image).path.delete_prefix("/")).file?
  doc
end
nav = maker.fetch("nav").to_h { |item| [item.fetch("id"), page.call(item.fetch("url"))] }
archived = maker.fetch("archive_only", [])
abort "Unknown archive-only entry" unless (archived - ids).empty? && archived == archived.uniq
selection = videos.reject { |v| archived.include?(v.fetch("id")) }
archive = nav.fetch("videos").css("a.video").map { |a| a["href"] }
abort "Incorrect video selection" unless archive == selection.map { |v| v.fetch("url") }
links = nav.fetch("blog").css("ul.log a").map { |a| a["href"] }
posts = root.glob("posts/*/index.html").map { |p| "/" + p.dirname.relative_path_from(root).to_s + "/" }
abort "Missing or duplicated journal permalinks" unless links.sort == posts.sort && links == links.uniq
abort "Missing articles from the Blogger archive" if links.length < 339
search = nav.fetch("blog").at_css("[data-full-text]")["data-full-text"]
entries = JSON.parse((root + search.delete_prefix("/")).read(encoding: "UTF-8"))
abort "Search index differs from the journal" unless entries.map { |entry| entry.fetch("url") }.sort == posts.sort
timeline = page.call("/archives/").css("ul.log a").map { |a| a["href"] }
abort "Timeline differs from the journal" unless timeline == links
tags = page.call("/tags/").css(".journal-index a").map { |a| URI::DEFAULT_PARSER.unescape(a["href"]) }
groups = root.glob("tags/*/index.html").map { |p| "/" + p.dirname.relative_path_from(root).to_s + "/" }
abort "Missing or duplicated tag pages" unless tags.sort == groups.sort && tags == tags.uniq
stories = maker.fetch("journal").keys
promoted = nav.fetch("safety").css("#journal .log a").map { |a| a["href"] }
abort "Journal references do not match the safety page" unless promoted == stories && (stories - posts).empty?

# Every sitemap URL must have exactly one public, indexable HTML destination.
origin = "https://mbbfm.live"
robots = (root + "robots.txt").read
abort "Missing sitemap directive" unless robots.lines.map(&:strip).include?("Sitemap: #{origin}/sitemap.xml")
abort "All crawlers blocked" if robots.match?(%r{^Disallow:\s*/\s*$}i)
sitemap = Nokogiri::XML((root + "sitemap.xml").read) { |cfg| cfg.strict.nonet }
locations = sitemap.xpath("//s:url/s:loc", "s" => "http://www.sitemaps.org/schemas/sitemap/0.9").map(&:text)
abort "Duplicate sitemap locations" unless locations.uniq == locations
canonicals = []
metadata = { "title" => {}, 'meta[name="description"]' => {} }
home = nav.fetch("home")
icons = home.css('head link[rel="icon"]').map { |link| link["href"] }
abort "Missing site icon" unless icons.include?("/favicon.ico") && icons.all? { |path| (root + path.delete_prefix("/")).file? }
identity = lambda do |doc, type|
  graphs = doc.css('script[type="application/ld+json"]').map { |el| JSON.parse(el.text) }
  abort "Expected a single #{type} identity" unless graphs.one? && graphs.first["@type"] == type
  graphs.first
end
website = identity.call(home, "WebSite")
brand = "Made by Bruce from Malaysia"
abort "Wrong site identity" unless website.values_at("name", "alternateName", "url") == ["MBBFM", brand, "#{origin}/"]
about = nav.fetch("about")
profile = identity.call(about, "ProfilePage")
person = profile.fetch("mainEntity")
abort "Wrong profile" unless person.values_at("@type", "name", "url") == ["Person", "Bruce", "#{origin}/about/"]
abort "Mismatched author" unless website.dig("author", "@id") == person["@id"] && person["@id"] == "#{origin}/about/#bruce"
abort "Profile does not match the channel" unless person.fetch("sameAs").include?(maker.fetch("channel")) &&
  about.at_css("#bruce") && about.at_css("main").text.include?(brand) &&
  person.fetch("alternateName").all? { |name| about.at_css("main").text.include?(name) }
abort "Missing Google verification" unless home.at_css('head meta[name="google-site-verification"]')&.[]("content").to_s.length > 0

# Cover generated archive pages, pagination and 404, as well as hand-written tabs.
pages = root.glob("**/*.html")
pages.each do |path|
  doc = Nokogiri::HTML5.parse(path.read(encoding: "UTF-8"), max_tree_depth: 700)
  url = "/" + path.relative_path_from(root).to_s.delete_suffix("index.html")
  noindex = doc.css('head meta[name="robots"]').any? { |meta| meta["content"].to_s.match?(/\b(noindex|none)\b/i) }
  abort "Unexpected indexing directive at #{url}" if noindex != (url == "/404.html")
  unless noindex
    hrefs = doc.css('head link[rel="canonical"]').map { |link| link["href"] }
    abort "Canonical mismatch at #{url}" unless hrefs.one? && URI::DEFAULT_PARSER.unescape(hrefs.first) == origin + url
    canonicals << hrefs.first
    graph = JSON.parse(doc.at_css('head script[type="application/ld+json"]').text)
    image = graph["image"]
    if image.is_a?(Hash)
      abort "Invalid schema image at #{url}" unless image["@type"] == "ImageObject" && !image.key?("alt")
      alt = doc.at_css('meta[property="og:image:alt"]')&.[]("content")
      abort "Missing image description at #{url}" if alt && image["description"] != alt
    end
    metadata.each do |selector, seen|
      elements = doc.css("head #{selector}")
      value = (elements.first&.[]("content") || elements.first&.text).to_s.strip
      abort "Expected one nonempty #{selector} on #{url}" unless elements.one? && !value.empty?
      warn "Shared #{selector} on #{seen[value]} and #{url}" if seen.key?(value)
      seen[value] = url
    end
  end
  targets = maker["nav"].map do |entry|
    url.start_with?("/en/before-you-pay/") && entry["id"] == "safety" ? "/en/before-you-pay/" : entry["url"]
  end
  abort "Missing shared navigation on #{url}" unless doc.css(".site-top nav a").map { |a| a["href"] } == targets
  abort "Inconsistent layout on #{url}" unless doc.at_css("link[href^='/assets/maker/site.css?']") &&
    doc.at_css("#contact #email") && doc.css("main h1").one? && !doc.at_css("#sidebar")
  if groups.include?(url)
    members = doc.css("ul.log a").map { |a| a["href"] }
    abort "Invalid group on #{url}" if members.empty? || !(members - posts).empty?
  end
  next unless posts.include?(url)
  next if doc.at_css(".chapter-body")

  abort "Missing journal layout on #{url}" unless doc.at_css(".journal-post .prose") && doc.at_css(".post-meta time")
  abort "Blogger styles on #{url}" if doc.at_css(".prose [style], .prose style")
  abort "Historical notice mismatch on #{url}" unless !!doc.at_css(".journal-note") == stories.include?(url)
end
abort "Sitemap and public URLs differ" unless locations.sort == canonicals.sort
puts "Verified #{locations.size} unique sitemap URLs, indexing directives and site identity."
puts "Checked shared layout on #{pages.size} pages, #{groups.size} tag groups and #{stories.size} journal links."
topics = maker.fetch("topics").flat_map { |group| group.fetch("keys") }
abort "Video topic mismatch" unless (topics - (ids - archived)).empty? && topics.uniq == topics
maker.fetch("picks").each do |pick|
  abort "Homepage video missing" unless (ids - archived).include?(pick.fetch("id"))
  next unless pick["guide"]

  abort "Homepage guide mismatch" unless warnings.fetch(pick["guide"]).fetch("video") == pick.fetch("id")
end
warnings.each do |slug, item|
  url = "/before-you-pay/#{slug}/"
  abort "Guide not listed" unless nav.fetch("safety").css("a").any? { |a| a["href"] == url }
  guide = page.call(url)
  abort "Missing bilingual guide" unless guide.at_css("#english") && guide.at_css(".answer")
  %w[video video_en].each do |field|
    next unless item[field]

    entry = videos.find { |v| v["id"] == item[field] }
    abort "Missing matching public video at #{url}" unless entry && guide.css("a").any? { |a| a["href"] == entry["url"] }
  end
  sources = guide.css(".sources a").map { |a| a["href"] }
  abort "Missing official sources" unless sources.any? && sources.all? { |href| href.start_with?("https://") }
end
lookup = load_data.call("guide_lookup")
abort "Guide search data out of date" unless lookup.keys.sort == warnings.keys.sort
([""] + warnings.keys).each do |slug|
  zh = "/before-you-pay/" + (slug.empty? ? "" : "#{slug}/")
  en = "/en#{zh}"
  { "zh-Hans" => zh, "en" => en }.each do |lang, url|
    doc = page.call(url)
    abort "Incorrect page language on #{url}" unless doc.at_css("html")["lang"] == lang
    { "zh-Hans" => zh, "en" => en, "x-default" => zh }.each do |code, alt|
      link = doc.at_css("link[hreflang='#{code}']")
      abort "Missing alternate #{code} on #{url}" unless link && link["href"] == "https://mbbfm.live#{alt}"
    end
    if slug.empty?
      links = doc.css(".safety-list a[data-item]")
      abort "No situation search at #{url}" unless links.size == warnings.size && doc.at_css("[data-guides] #guide-query")
      abort "Missing lookup terms" if links.any? { |a| a["data-aliases"].to_s.strip.empty? || !a["href"].start_with?(url) }
      next
    end
    item, terms = warnings.fetch(slug), lookup.fetch(slug)
    suffix = lang == "en" ? "_en" : ""
    source_links = doc.css(".sources a")
    abort "Source mismatch #{url}" unless source_links.map { |a| a["href"] } == item["sources"].map { |r| r["url"] }
    abort "Missing English labels #{url}" unless source_links.size == terms.fetch("ref").size
    abort "Wrong source video #{url}" unless doc.css(".guide-media a").any? { |a| a["href"].include?(item["video"]) }
    abort "Missing phrase #{url}" unless doc.at_css("[data-phrase-line]").text == item.fetch("say#{suffix}")
    abort "Missing answer #{url}" unless doc.at_css(".answer").text == item.fetch("answer#{suffix}") && doc.css("#check + ol li").length == 3
    names = doc.css('script[type="application/ld+json"]').map { |el| JSON.parse(el.text)["@type"] }
    abort "Missing guide breadcrumb #{url}" unless names.count("BreadcrumbList") == 1
    abort "Missing related links #{url}" unless doc.css(".related-checks a").size == 2
  end
end
Nokogiri::XML((root + "feed.xml").read) { |config| config.strict.nonet }
puts "Verified #{posts.size} articles, #{selection.size} selected videos, #{warnings.size} guides, canonical URLs, contact links, social images and feeds."
