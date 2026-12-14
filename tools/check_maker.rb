# frozen_string_literal: true

# Offline semantic checks complement html-proofer. Run after a production build.
require "nokogiri"
require "yaml"
require "uri"
require "pathname"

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
%w[sitemap.xml feed.xml].each do |file|
  Nokogiri::XML((root + file).read) { |config| config.strict.nonet }
end
puts "Verified #{posts.size} articles, #{selection.size} selected videos, #{warnings.size} guides, canonical URLs, contact links, social images and feeds."
