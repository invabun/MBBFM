# frozen_string_literal: true

require "nokogiri"

# The importer kept Blogger's year, month and slug in each filename. Resolve
# links only after imported_routes has assigned the public URLs for collisions.
last_import = "2025-04-02"
blogger_links = {}
Jekyll::Hooks.register :site, :pre_render do |site|
  blogger_links.clear
  site.posts.docs.group_by do |post|
    File.basename(post.path, ".md").sub(/\A(\d{4})-(\d{2})-\d{2}-/, '/\1/\2/') + ".html"
  end.each do |path, posts|
    next unless posts.one? && posts.first.date.strftime("%F") <= last_import

    blogger_links[path] = posts.first.url
  end
  site.tags.each_key do |tag|
    blogger_links["/search/label/#{tag}"] = "/tags/#{Jekyll::Utils.slugify(tag)}/"
  end
  # Two posts reused November's slug. The October link names the Nov 1
  # article explicitly. Chapter 1 links to Chapter 2 under both July aliases.
  blogger_links["/2013/11/blog-post.html"] = "/posts/2013-11-01-blog-post/"
  blogger_links["/2014/07/blog-post_4160.html"] = "/posts/2014-07-20-blog-post_20/"
end

# Fix the markup emitted by the Blogger import at render time. Leave the source
# archives, excerpts and author-supplied image descriptions under version control.
Jekyll::Hooks.register :posts, :post_convert do |post|
  next if post.date.strftime("%F") > last_import || !post.content.include?("<")

  doc = Nokogiri::HTML5.fragment(post.content, max_tree_depth: 600)
  # Keep the words, emphasis and anchors. Pasted fonts, hard-coded colours,
  # fixed columns and Blogger badge styles must not override the reading theme.
  doc.css("style").remove
  doc.css("h1").each { |heading| heading.name = "h2" }
  doc.css("[style], [align], [bgcolor], [border], [cellpadding], [cellspacing], [width], [height]").each do |node|
    style = node["style"].to_s
    node.add_class("emphasis") if style.match?(/font-weight:\s*(bold|[7-9]00)\b/i)
    node.add_class("italic") if style.match?(/font-style:\s*italic/i)
    node.add_class("underline") if style.match?(/text-decoration:\s*underline/i)
    %w[style align bgcolor border cellpadding cellspacing].each { |key| node.remove_attribute(key) }
    next if %w[img iframe].include?(node.name)

    %w[width height].each { |key| node.remove_attribute(key) }
  end
  doc.css("span").reverse_each do |span|
    span.replace(span.children) if span.attributes.empty?
  end
  doc.css("a[href]").each do |link|
    path = link["href"][%r{\Ahttps?://ahbundance\.blogspot\.com(/[^?#]+)\z}, 1]
    next unless path

    local = blogger_links[Jekyll::URL.unescape_path(path)]
    next unless local

    link["href"] = post.site.config["baseurl"].to_s + local
    link.remove_attribute("target")
  end
  doc.css("a[name='more']:not([href])").each_with_index do |mark, i|
    mark.name = "span"
    mark.remove_attribute("name")
    mark["id"] = i.zero? ? "more" : "more-#{i}"
    # Retain the fragment target without the empty lines around Blogger's cut.
    mark.next_sibling.remove while mark.next_sibling&.name == "br"
  end

  # Windows-only image references were never accessible to readers. Recover
  # checklists, identify missing images and never emit the author's local path.
  doc.css("img[src]").each_with_index do |image, index|
    src = image["src"]
    if src.match?(%r{\Afile:}i)
      label = case src
              when /entodo_unchecked\.png\z/i then "☐ "
              when /entodo_checked\.png\z/i then "☑ "
              else "〔原图未随旧博客迁移〕"
              end
      image.replace(Nokogiri::XML::Text.new(label, doc.document))
      next
    end
    image["loading"] ||= "lazy"
    image["decoding"] ||= "async"
    next unless image["alt"].nil?

    label = image["title"].to_s.strip
    label = image.parent["title"].to_s.strip if label.empty?
    label = "《#{post.data['title'].to_s.strip}》插图 #{index + 1}" if label.empty?
    image["alt"] = label
  end

  # Flash is no longer supported. Link to confirmed public videos directly
  # without running an old plug-in or loading a player before the first click.
  doc.css("object.BLOGGER-youtube-video").each do |player|
    movie = player.at_css("embed[src]")&.[]("src").to_s
    id = movie[%r{(?:youtube\.com|youtube\.googleapis\.com)/v/([\w-]{11})}, 1]
    next unless id

    if %w[JZ2-smdT_WU _YtcrVpgijw q25N_-45Ct4 tfDOh_HiAA0].include?(id)
      link = Nokogiri::XML::Node.new("a", doc.document)
      link["href"] = "https://www.youtube.com/watch?v=#{id}"
      link.content = "在 YouTube 观看原视频"
      player.replace(link)
    else
      player.replace(Nokogiri::XML::Text.new("〔旧文所附视频暂时无法访问〕", doc.document))
    end
  end

  doc.css("iframe").each_with_index do |embed, index|
    embed["title"] ||= "#{post.data['title'].to_s.strip} · 视频 #{index + 1}"
    embed["loading"] ||= "lazy"
  end

  # Browsers can block mixed content on the HTTPS site. Only convert schemes
  # on real resource attributes, never URLs in quoted text or code examples.
  doc.css("[href], [src], [data], param[value], [background], [poster], [data-src], [data-href], [data-thumbnail-src]").each do |node|
    %w[href src data value background poster data-src data-href data-thumbnail-src].each do |key|
      value = node[key]
      next unless value && value.match?(%r{\A(?:http:)?//}i)

      node[key] = value.sub(%r{\A(?:http:)?//}i, "https://").gsub(" ", "%20")
    end
  end
  # Some imported entries have no paragraph break. Avoid embedding the whole
  # post or inline script source three more times in the page metadata.
  if post.data["description"].to_s.empty?
    preview = doc.xpath(".//text()[not(ancestor::script)]").map(&:text).join.gsub(/[[:space:]]+/, " ").strip
    # Some entries are just a player or a linked thumbnail. A homepage
    # description tells readers nothing about the video in the archive.
    if preview.empty? && doc.at_css('iframe[src*="youtube.com/embed/"], a[href*="youtube.com/watch"]')
      date = post.date.strftime("%Y 年 %-m 月 %-d 日")
      preview = "Bruce 在 #{date}的日志中分享了视频《#{post.data.fetch('title').strip}》。"
    end
    post.data["description"] = preview.length > 140 ? "#{preview[0, 139]}…" : preview unless preview.empty?
  end
  post.content = doc.to_html
end
