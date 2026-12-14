# frozen_string_literal: true

require "nokogiri"

# Fix the markup emitted by the Blogger import at render time. Leave the source
# archives, excerpts and author-supplied image descriptions under version control.
Jekyll::Hooks.register :posts, :post_convert do |post|
  next if post.date.strftime("%F") > "2025-04-02" || !post.content.include?("<")

  doc = Nokogiri::HTML5.fragment(post.content, max_tree_depth: 600)
  doc.css("a[name='more']:not([href])").each_with_index do |mark, i|
    mark.name = "span"
    mark.remove_attribute("name")
    mark["id"] = i.zero? ? "more" : "more-#{i}"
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
  doc.css("[href], [src], [data], param[value], [background], [poster], [style], [data-src], [data-href], [data-thumbnail-src]").each do |node|
    %w[href src data value background poster data-src data-href data-thumbnail-src].each do |key|
      value = node[key]
      next unless value && value.match?(%r{\A(?:http:)?//}i)

      node[key] = value.sub(%r{\A(?:http:)?//}i, "https://").gsub(" ", "%20")
    end
    node["style"] = node["style"].gsub(%r{(url\(\s*["']?)(?:http:)?//}i, '\1https://') if node["style"]
  end
  post.content = doc.to_html
end
